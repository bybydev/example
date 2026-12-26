import Foundation

public enum DetectedTextEncoding: String, Codable, Sendable, Equatable {
  case utf8
  case utf8BOM
  case utf16LittleEndian
  case utf16BigEndian
  case utf32LittleEndian
  case utf32BigEndian
  case windowsCP1252
  case isoLatin1
}

public struct DecodedText: Sendable, Equatable {
  public let text: String
  public let encoding: DetectedTextEncoding
  public let isLossy: Bool

  public init(text: String, encoding: DetectedTextEncoding, isLossy: Bool = false) {
    self.text = text
    self.encoding = encoding
    self.isLossy = isLossy
  }
}

/// Deterministic text decoder that handles UTF-8, UTF-16/UTF-32 (with BOM),
/// conservative BOM-less UTF-16, and Windows-1252 / ISO Latin-1 fallbacks while
/// rejecting binary files.
public enum TextEncodingDetector {
  /// Maximum prefix sample examined for binary/control-byte heuristics.
  private static let sampleByteLimit = 65_536

  public static func decode(_ data: Data) -> DecodedText? {
    if data.isEmpty {
      return DecodedText(text: "", encoding: .utf8)
    }

    // 1. Explicit Byte Order Marks (check 4-byte UTF-32 before 2-byte UTF-16).
    if data.count >= 4 {
      let b0 = data[data.startIndex]
      let b1 = data[data.index(data.startIndex, offsetBy: 1)]
      let b2 = data[data.index(data.startIndex, offsetBy: 2)]
      let b3 = data[data.index(data.startIndex, offsetBy: 3)]

      if b0 == 0xFF, b1 == 0xFE, b2 == 0x00, b3 == 0x00 {
        let payload = data.dropFirst(4)
        if let decoded = String(data: payload, encoding: .utf32LittleEndian),
          isPlausibleText(decoded)
        {
          return DecodedText(text: decoded, encoding: .utf32LittleEndian)
        }
        return nil
      }
      if b0 == 0x00, b1 == 0x00, b2 == 0xFE, b3 == 0xFF {
        let payload = data.dropFirst(4)
        if let decoded = String(data: payload, encoding: .utf32BigEndian),
          isPlausibleText(decoded)
        {
          return DecodedText(text: decoded, encoding: .utf32BigEndian)
        }
        return nil
      }
    }

    if data.count >= 3 {
      let b0 = data[data.startIndex]
      let b1 = data[data.index(data.startIndex, offsetBy: 1)]
      let b2 = data[data.index(data.startIndex, offsetBy: 2)]
      if b0 == 0xEF, b1 == 0xBB, b2 == 0xBF {
        let payload = data.dropFirst(3)
        if !containsNullByte(in: payload),
          let decoded = String(data: payload, encoding: .utf8),
          isPlausibleText(decoded)
        {
          return DecodedText(text: decoded, encoding: .utf8BOM)
        }
        return nil
      }
    }

    if data.count >= 2 {
      let b0 = data[data.startIndex]
      let b1 = data[data.index(data.startIndex, offsetBy: 1)]
      if b0 == 0xFF, b1 == 0xFE {
        let payload = data.dropFirst(2)
        if let decoded = String(data: payload, encoding: .utf16LittleEndian),
          isPlausibleText(decoded)
        {
          return DecodedText(text: decoded, encoding: .utf16LittleEndian)
        }
        return nil
      }
      if b0 == 0xFE, b1 == 0xFF {
        let payload = data.dropFirst(2)
        if let decoded = String(data: payload, encoding: .utf16BigEndian),
          isPlausibleText(decoded)
        {
          return DecodedText(text: decoded, encoding: .utf16BigEndian)
        }
        return nil
      }
    }

    // 2. Conservative BOM-less UTF-16 heuristic (e.g. Windows/Excel exports).
    if let utf16 = detectBOMLessUTF16(data) {
      return utf16
    }

    // 3. Any remaining NUL byte indicates binary data.
    if containsNullByte(in: data) {
      return nil
    }

    // 4. Strict UTF-8.
    if let utf8 = String(data: data, encoding: .utf8), isPlausibleText(utf8) {
      return DecodedText(text: utf8, encoding: .utf8)
    }

    // 5. Legacy single-byte fallback (Windows-1252 then ISO Latin-1) only when
    // byte distribution looks like prose/data rather than compressed binary.
    if !looksLikeSingleByteText(data) {
      return nil
    }

    if let cp1252 = String(data: data, encoding: .windowsCP1252), isPlausibleText(cp1252) {
      return DecodedText(text: cp1252, encoding: .windowsCP1252, isLossy: false)
    }

    if let latin1 = String(data: data, encoding: .isoLatin1), isPlausibleText(latin1) {
      return DecodedText(text: latin1, encoding: .isoLatin1, isLossy: false)
    }

    return nil
  }

  public static func isLikelyText(_ data: Data) -> Bool {
    decode(data) != nil
  }

  private static func containsNullByte(in data: Data) -> Bool {
    let limit = min(data.count, sampleByteLimit)
    let prefix = data.prefix(limit)
    return prefix.contains(0x00)
  }

  private static func detectBOMLessUTF16(_ data: Data) -> DecodedText? {
    guard data.count >= 4, data.count % 2 == 0 else { return nil }
    let sampleLength = min(data.count, sampleByteLimit) & ~1
    guard sampleLength >= 4 else { return nil }

    var evenNulls = 0
    var oddNulls = 0
    let pairCount = sampleLength / 2

    data.withUnsafeBytes { raw in
      guard let bytes = raw.bindMemory(to: UInt8.self).baseAddress else { return }
      var i = 0
      while i < sampleLength {
        if bytes[i] == 0x00 { evenNulls += 1 }
        if bytes[i + 1] == 0x00 { oddNulls += 1 }
        i += 2
      }
    }

    let evenRatio = Double(evenNulls) / Double(pairCount)
    let oddRatio = Double(oddNulls) / Double(pairCount)

    // Expect strong alternation: one lane mostly NUL (ASCII high byte) and the
    // other almost never NUL.
    if oddRatio >= 0.45 && evenRatio <= 0.05 {
      if let decoded = String(data: data, encoding: .utf16LittleEndian),
        isPlausibleText(decoded)
      {
        return DecodedText(text: decoded, encoding: .utf16LittleEndian)
      }
    } else if evenRatio >= 0.45 && oddRatio <= 0.05 {
      if let decoded = String(data: data, encoding: .utf16BigEndian),
        isPlausibleText(decoded)
      {
        return DecodedText(text: decoded, encoding: .utf16BigEndian)
      }
    }

    return nil
  }

  private static func looksLikeSingleByteText(_ data: Data) -> Bool {
    let limit = min(data.count, sampleByteLimit)
    guard limit > 0 else { return true }

    var suspiciousControl = 0
    data.prefix(limit).withUnsafeBytes { raw in
      guard let bytes = raw.bindMemory(to: UInt8.self).baseAddress else { return }
      for i in 0..<limit {
        let byte = bytes[i]
        if byte == 0x00 {
          suspiciousControl = limit
          return
        }
        // Disallow C0 controls other than TAB (0x09), LF (0x0A), FF (0x0C), CR (0x0D), ESC (0x1B).
        if byte < 0x20, byte != 0x09, byte != 0x0A, byte != 0x0C, byte != 0x0D, byte != 0x1B {
          suspiciousControl += 1
        }
      }
    }
    return Double(suspiciousControl) / Double(limit) <= 0.01
  }

  private static func isPlausibleText(_ string: String) -> Bool {
    if string.isEmpty { return true }
    var checked = 0
    var disallowedControl = 0
    let scalarLimit = 32_768

    for scalar in string.unicodeScalars {
      if checked >= scalarLimit { break }
      checked += 1
      let v = scalar.value
      if v == 0x00 { return false }
      if v < 0x20, v != 0x09, v != 0x0A, v != 0x0C, v != 0x0D, v != 0x1B {
        disallowedControl += 1
      } else if v == 0x7F {
        disallowedControl += 1
      }
    }

    guard checked > 0 else { return true }
    return Double(disallowedControl) / Double(checked) <= 0.01
  }
}
