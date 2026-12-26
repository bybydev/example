import CoreGraphics
import Foundation
import QuartzCore

/// Geometry for the moving parts only. Static rendering remains available without a window.
package struct TimelineMotion {
  let sparkle: CGRect?
  let tint: RGBA
  let centers: [CGRect]
  let centerTint: RGBA

  package init?(timeline: ActivityTimelineLayoutData?, theme: TranscriptTheme) {
    guard let timeline, timeline.isStreaming else { return nil }
    sparkle = timeline.primaryIcon == .activity ? timeline.headerIconRect : nil
    tint = timeline.headerTint(theme)
    centerTint = theme.textSecondaryRGBA
    centers = timeline.usesSummaryWrapper ? timeline.steps.compactMap { step in
      step.isStreaming && !step.isOrangeTinted ? step.nodeCenterRect : nil
    } : []
    if sparkle == nil && centers.isEmpty { return nil }
  }

  package init?(placeholder: ErrorBannerLayoutData?, theme: TranscriptTheme) {
    guard let placeholder, placeholder.kind == .streamingPlaceholder,
      let rect = placeholder.iconRect else { return nil }
    sparkle = rect
    tint = theme.textSecondaryRGBA
    centers = []
    centerTint = theme.textSecondaryRGBA
  }
}

/// Reconcile layers in place across streaming snapshots. The canvas draws everything else.
@MainActor
package final class TimelineMotionLayers {
  private var sparkle: CALayer?
  private var centers: [CALayer] = []
  package var isActive: Bool { sparkle != nil || !centers.isEmpty }

  package init() {}

  package func update(
    _ motion: TimelineMotion?, on host: CALayer?, image: @autoclosure () -> CGImage?
  ) {
    guard motion != nil || isActive else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }

    guard let motion, let host else {
      clear()
      return
    }

    // A placeholder and its first timeline can be different cells. Anchor both
    // to the same clock so replacing a cell does not reset the animation.
    let now = host.convertTime(CACurrentMediaTime(), from: nil)
    if let rect = motion.sparkle {
      if sparkle == nil {
        guard let image = image() else {
          clear()
          return
        }
        let layer = CALayer()
        let mask = CALayer()
        mask.contents = image
        layer.mask = mask
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.fromValue = 0
        spin.toValue = Double.pi * 2
        spin.duration = 4
        spin.beginTime = now - now.truncatingRemainder(dividingBy: spin.duration)
        spin.timingFunction = CAMediaTimingFunction(name: .linear)
        spin.repeatCount = .infinity
        spin.isRemovedOnCompletion = false
        layer.add(spin, forKey: "rotation")
        sparkle = layer
      }
      if let sparkle {
        if sparkle.superlayer !== host { host.addSublayer(sparkle) }
        sparkle.bounds = CGRect(origin: .zero, size: rect.size)
        sparkle.position = CGPoint(x: rect.midX, y: rect.midY)
        sparkle.mask?.frame = sparkle.bounds
        sparkle.backgroundColor = motion.tint.cgColor
      }
    } else {
      sparkle?.removeFromSuperlayer()
      sparkle = nil
    }

    while centers.count > motion.centers.count {
      centers.removeLast().removeFromSuperlayer()
    }
    for (index, rect) in motion.centers.enumerated() {
      if index == centers.count {
        let dot = CALayer()
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 1
        pulse.toValue = 0.35
        pulse.duration = 0.8
        pulse.beginTime = now - now.truncatingRemainder(dividingBy: pulse.duration * 2)
        pulse.autoreverses = true
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        pulse.repeatCount = .infinity
        pulse.isRemovedOnCompletion = false
        dot.add(pulse, forKey: "pulse")
        centers.append(dot)
      }
      let dot = centers[index]
      if dot.superlayer !== host { host.addSublayer(dot) }
      dot.frame = rect
      dot.cornerRadius = rect.width / 2
      dot.backgroundColor = motion.centerTint.cgColor
    }
  }

  private func clear() {
    sparkle?.removeFromSuperlayer()
    sparkle = nil
    for dot in centers { dot.removeFromSuperlayer() }
    centers.removeAll()
  }
}
