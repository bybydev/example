import SwiftUI

/// Compact live audio level waveform for both iOS and macOS composer recording bars.
public struct VoiceWaveformView: View {
  public let levels: [Float]
  public var tint: Color
  public var barWidth: CGFloat
  public var barSpacing: CGFloat
  public var minBarHeight: CGFloat
  public var maxBarHeight: CGFloat

  public init(
    levels: [Float],
    tint: Color,
    barWidth: CGFloat = 2.5,
    barSpacing: CGFloat = 2.5,
    minBarHeight: CGFloat = 3,
    maxBarHeight: CGFloat = 18
  ) {
    self.levels = levels
    self.tint = tint
    self.barWidth = barWidth
    self.barSpacing = barSpacing
    self.minBarHeight = minBarHeight
    self.maxBarHeight = maxBarHeight
  }

  public var body: some View {
    HStack(alignment: .center, spacing: barSpacing) {
      ForEach(Array(levels.enumerated()), id: \.offset) { _, level in
        let clamped = CGFloat(min(max(level, 0), 1))
        let barHeight = minBarHeight + clamped * (maxBarHeight - minBarHeight)
        Capsule(style: .continuous)
          .fill(tint.opacity(0.35 + Double(clamped) * 0.65))
          .frame(width: barWidth, height: barHeight)
      }
    }
    .frame(height: maxBarHeight, alignment: .center)
    .animation(.easeOut(duration: 0.08), value: levels)
    .accessibilityHidden(true)
  }
}
