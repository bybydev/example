import AVFAudio
import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import Testing

@testable import BYOKFiles

private struct MockAudioTranscriber: AudioTranscribing {
  let segments: [MediaTranscriptSegment]

  func transcribe(fileURL: URL, locale: Locale) async throws -> [MediaTranscriptSegment] {
    #expect(FileManager.default.fileExists(atPath: fileURL.path))
    return segments
  }
}

struct MediaDocumentReaderTests {
  private func makeTempDirectory() throws -> URL {
    let dir = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-media-tests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  private func makeWAVFile(at url: URL, durationSeconds: Double = 1.0) throws {
    let sampleRate: Double = 16_000
    let frameCount = AVAudioFrameCount(sampleRate * durationSeconds)
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount))
    buffer.frameLength = frameCount
    if let channel = buffer.floatChannelData?[0] {
      for i in 0..<Int(frameCount) {
        channel[i] = sinf(Float(i) * 2.0 * .pi * 440.0 / Float(sampleRate)) * 0.1
      }
    }
    let file = try AVAudioFile(forWriting: url, settings: format.settings)
    try file.write(from: buffer)
  }

  private func makeMP4Video(at url: URL, includeAudio: Bool) async throws {
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)

    let videoSettings: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: 64,
      AVVideoHeightKey: 64,
    ]
    let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    videoInput.expectsMediaDataInRealTime = false
    let pixelAdaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: videoInput,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: 64,
        kCVPixelBufferHeightKey as String: 64,
      ]
    )
    writer.add(videoInput)

    var audioInput: AVAssetWriterInput?
    if includeAudio {
      let audioSettings: [String: Any] = [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVSampleRateKey: 44_100,
        AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: 64_000,
      ]
      let input = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
      input.expectsMediaDataInRealTime = false
      writer.add(input)
      audioInput = input
    }

    #expect(writer.startWriting() == true)
    writer.startSession(atSourceTime: .zero)

    // Write 4 video frames over ~0.4s.
    var pixelBuffer: CVPixelBuffer?
    let status = CVPixelBufferCreate(
      kCFAllocatorDefault,
      64,
      64,
      kCVPixelFormatType_32BGRA,
      nil,
      &pixelBuffer
    )
    #expect(status == kCVReturnSuccess)
    let buffer = try #require(pixelBuffer)

    for frameIndex in 0..<4 {
      while !videoInput.isReadyForMoreMediaData {
        try await Task.sleep(for: .milliseconds(5))
      }
      let pts = CMTime(value: CMTimeValue(frameIndex), timescale: 10)
      #expect(pixelAdaptor.append(buffer, withPresentationTime: pts) == true)
    }

    if let audioInput {
      let sampleCount = 22_050 // 0.5s at 44.1 kHz
      let pcmBytes = Data(count: sampleCount * MemoryLayout<Int16>.size)
      var asbd = AudioStreamBasicDescription(
        mSampleRate: 44_100,
        mFormatID: kAudioFormatLinearPCM,
        mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
        mBytesPerPacket: 2,
        mFramesPerPacket: 1,
        mBytesPerFrame: 2,
        mChannelsPerFrame: 1,
        mBitsPerChannel: 16,
        mReserved: 0
      )
      var formatDesc: CMAudioFormatDescription?
      #expect(
        CMAudioFormatDescriptionCreate(
          allocator: kCFAllocatorDefault,
          asbd: &asbd,
          layoutSize: 0,
          layout: nil,
          magicCookieSize: 0,
          magicCookie: nil,
          extensions: nil,
          formatDescriptionOut: &formatDesc
        ) == noErr
      )
      let desc = try #require(formatDesc)

      var blockBuffer: CMBlockBuffer?
      #expect(
        CMBlockBufferCreateWithMemoryBlock(
          allocator: kCFAllocatorDefault,
          memoryBlock: nil,
          blockLength: pcmBytes.count,
          blockAllocator: kCFAllocatorDefault,
          customBlockSource: nil,
          offsetToData: 0,
          dataLength: pcmBytes.count,
          flags: 0,
          blockBufferOut: &blockBuffer
        ) == noErr
      )
      let block = try #require(blockBuffer)
      pcmBytes.withUnsafeBytes { raw in
        if let base = raw.baseAddress {
          _ = CMBlockBufferReplaceDataBytes(
            with: base,
            blockBuffer: block,
            offsetIntoDestination: 0,
            dataLength: pcmBytes.count
          )
        }
      }

      var sampleBuffer: CMSampleBuffer?
      var timing = CMSampleTimingInfo(
        duration: CMTime(value: 1, timescale: 44_100),
        presentationTimeStamp: .zero,
        decodeTimeStamp: .invalid
      )
      var sampleSize = 2
      #expect(
        CMSampleBufferCreateReady(
          allocator: kCFAllocatorDefault,
          dataBuffer: block,
          formatDescription: desc,
          sampleCount: sampleCount,
          sampleTimingEntryCount: 1,
          sampleTimingArray: &timing,
          sampleSizeEntryCount: 1,
          sampleSizeArray: &sampleSize,
          sampleBufferOut: &sampleBuffer
        ) == noErr
      )
      let audioSample = try #require(sampleBuffer)

      while !audioInput.isReadyForMoreMediaData {
        try await Task.sleep(for: .milliseconds(5))
      }
      #expect(audioInput.append(audioSample) == true)
      audioInput.markAsFinished()
    }

    videoInput.markAsFinished()

    await writer.finishWriting()
    #expect(writer.status == .completed)
  }

  @Test func extractsAudioWithDurationMetadataAndTimedTranscriptUnits() async throws {
    let dir = try makeTempDirectory()
    defer { try? FileManager.default.removeItem(at: dir) }

    let wavURL = dir.appendingPathComponent("meeting.wav")
    try makeWAVFile(at: wavURL, durationSeconds: 1.5)

    let mock = MockAudioTranscriber(segments: [
      MediaTranscriptSegment(text: "Welcome to the weekly sync.", startTime: 0, endTime: 4),
      MediaTranscriptSegment(text: "Next we ship audio support.", startTime: 5, endTime: 10),
    ])
    let extractor = DocumentExtractor(readers: [AudioDocumentReader(transcriber: mock)])

    let doc = try await extractor.extract(
      at: wavURL,
      options: DocumentExtractionOptions(startAccessingSecurityScopedResource: false)
    )

    #expect(doc.format == .audio)
    #expect(doc.metadata[DocumentMetadataKey.duration] == "00:01")
    #expect(doc.units.count == 1)
    #expect(doc.units[0].location == .timestamp("00:00–00:10"))
    #expect(doc.fullText.contains("[00:00] Welcome to the weekly sync."))
    #expect(doc.fullText.contains("[00:05] Next we ship audio support."))

    let prompt = doc.renderForPrompt()
    #expect(prompt.text.contains("Duration: 00:01"))
  }

  @Test func extractsVideoAudioTrackAndHandlesSilentVideo() async throws {
    let dir = try makeTempDirectory()
    defer { try? FileManager.default.removeItem(at: dir) }

    let talkingURL = dir.appendingPathComponent("demo.mp4")
    try await makeMP4Video(at: talkingURL, includeAudio: true)

    let mock = MockAudioTranscriber(segments: [
      MediaTranscriptSegment(text: "Walkthrough of the new file pipeline.", startTime: 0, endTime: 3),
    ])
    let videoReader = VideoDocumentReader(audioReader: AudioDocumentReader(transcriber: mock))
    let extractor = DocumentExtractor(readers: [videoReader])

    let doc = try await extractor.extract(
      at: talkingURL,
      options: DocumentExtractionOptions(startAccessingSecurityScopedResource: false)
    )
    #expect(doc.format == .video)
    #expect(doc.metadata[DocumentMetadataKey.duration] != nil)
    #expect(doc.fullText.contains("Walkthrough of the new file pipeline."))
    #expect(doc.warnings.contains { $0.code == .partialContent })
    #expect(doc.renderForPrompt().text.contains("Note: Audio transcript only; visual video frames were not included."))

    let silentURL = dir.appendingPathComponent("silent.mp4")
    try await makeMP4Video(at: silentURL, includeAudio: false)

    do {
      _ = try await extractor.extract(
        at: silentURL,
        options: DocumentExtractionOptions(startAccessingSecurityScopedResource: false)
      )
      Issue.record("Expected silent video rejection")
    } catch let error as BYOKFileError {
      #expect(error == .noAudioTrack(filename: "silent.mp4"))
      #expect(error.localizedDescription.contains("Gemini"))
    }
  }

  @Test func streamsPCMDirectlyFromVideoAndAudioViaAVAssetReader() async throws {
    let dir = try makeTempDirectory()
    defer { try? FileManager.default.removeItem(at: dir) }

    let targetFormat = try #require(
      AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true)
    )

    let wavURL = dir.appendingPathComponent("tone.wav")
    try makeWAVFile(at: wavURL, durationSeconds: 0.5)
    var wavFrames: AVAudioFrameCount = 0
    try await MediaAudioPCMReader.streamPCM(from: wavURL, targetFormat: targetFormat) { buffer in
      #expect(buffer.format == targetFormat)
      wavFrames += buffer.frameLength
    }
    #expect(wavFrames > 4_000)

    let mp4URL = dir.appendingPathComponent("clip.mp4")
    try await makeMP4Video(at: mp4URL, includeAudio: true)
    var mp4Frames: AVAudioFrameCount = 0
    try await MediaAudioPCMReader.streamPCM(from: mp4URL, targetFormat: targetFormat) { buffer in
      #expect(buffer.format == targetFormat)
      mp4Frames += buffer.frameLength
    }
    #expect(mp4Frames > 4_000)
  }
}
