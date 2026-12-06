import BYOKchatProviderCore
import Charts
import Foundation
import MacAppFoundation
import SwiftUI

// MARK: - Chart Metric & Adaptive Time-Series Model (Shared Core Aliases)

typealias MacAnalyticsChartMetric = UsageAnalyticsChartMetric
typealias MacAnalyticsChartGranularity = UsageAnalyticsChartGranularity
typealias MacAnalyticsTimeBucket = UsageAnalyticsTimeBucket
typealias MacAnalyticsTimeSeries = UsageAnalyticsTimeSeries
typealias MacAnalyticsTimeSeriesBuilder = UsageAnalyticsTimeSeriesBuilder

// MARK: - Interactive Activity Trend Chart Card

struct MacAnalyticsActivityChartCard: View {
  let series: MacAnalyticsTimeSeries
  @Binding var metric: MacAnalyticsChartMetric

  @Environment(\.macAppTheme) private var theme
  @State private var hoveredIndex: Int?

  private var hoveredBucket: MacAnalyticsTimeBucket? {
    guard let hoveredIndex, series.buckets.indices.contains(hoveredIndex) else { return nil }
    return series.buckets[hoveredIndex]
  }

  private var chartYMax: Double {
    let peak = series.peakBucket(for: metric)?.value(for: metric) ?? 0
    return peak > 0 ? peak * 1.16 : 1
  }

  private var chartColor: Color {
    switch metric {
    case .spend: theme.accent
    case .tokens: Color.teal
    case .requests: Color.indigo
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      headerRow

      if series.buckets.isEmpty || !series.hasAnyActivity {
        emptyChartState
      } else {
        chartBody
        footerSummaryStrip
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      theme.surface,
      in: RoundedRectangle(cornerRadius: 10, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .strokeBorder(theme.border, lineWidth: 1)
    }
    .onChange(of: series.buckets.count) { _, _ in
      hoveredIndex = nil
    }
  }

  private var headerRow: some View {
    HStack(alignment: .center, spacing: 10) {
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 6) {
          Image(systemName: "chart.bar.xaxis")
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(theme.accent)
          Text("Activity")
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(theme.textPrimary)
          Text("· \(series.granularity.captionLabel)")
            .font(.caption)
            .foregroundStyle(theme.textMuted)
        }

        if let bucket = hoveredBucket {
          Text(hoverSummary(for: bucket))
            .font(.caption.monospacedDigit())
            .foregroundStyle(theme.accent)
            .lineLimit(1)
        } else {
          Text(defaultSubtitle)
            .font(.caption)
            .foregroundStyle(theme.textSecondary)
            .lineLimit(1)
        }
      }

      Spacer(minLength: 8)

      HStack(spacing: 2) {
        ForEach(MacAnalyticsChartMetric.allCases) { option in
          let isSelected = metric == option
          Button {
            metric = option
          } label: {
            Text(option.rawValue)
              .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
              .foregroundStyle(isSelected ? theme.textPrimary : theme.textSecondary)
              .padding(.horizontal, 9)
              .frame(height: 24)
              .background(
                isSelected ? theme.surfaceRaised : Color.clear,
                in: RoundedRectangle(cornerRadius: 5, style: .continuous)
              )
              .overlay {
                if isSelected {
                  RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(theme.border, lineWidth: 0.75)
                }
              }
          }
          .buttonStyle(.plain)
        }
      }
      .padding(2)
      .background(
        theme.canvas.opacity(0.85),
        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
      )
      .overlay {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
          .strokeBorder(theme.border.opacity(0.8), lineWidth: 0.75)
      }
    }
  }

  private var chartBody: some View {
    let domainEnd = Double(max(0, series.buckets.count - 1)) + 0.5
    let tickValues = series.axisTickIndices.map(Double.init)

    return GeometryReader { outer in
      let estimatedPlotWidth = max(120, outer.size.width - 48)
      let slotWidth = estimatedPlotWidth / CGFloat(max(1, series.buckets.count))
      let barWidth = max(4, min(26, slotWidth * 0.62))

      Chart {
        ForEach(series.buckets) { bucket in
          let value = bucket.value(for: metric)
          let isHighlighted = hoveredIndex == bucket.index
          let isDimmed = hoveredIndex != nil && !isHighlighted

          BarMark(
            x: .value("Period", Double(bucket.index)),
            y: .value(metric.rawValue, value),
            width: .fixed(barWidth)
          )
          .foregroundStyle(
            LinearGradient(
              colors: [
                chartColor.opacity(isDimmed ? 0.30 : (isHighlighted ? 1.0 : 0.92)),
                chartColor.opacity(isDimmed ? 0.14 : (isHighlighted ? 0.72 : 0.48)),
              ],
              startPoint: .top,
              endPoint: .bottom
            )
          )
          .cornerRadius(barWidth < 10 ? 2.5 : 4)
        }

        if let hoveredBucket {
          RuleMark(x: .value("Selected", Double(hoveredBucket.index)))
            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .foregroundStyle(theme.textMuted.opacity(0.55))
        }
      }
      .chartXScale(domain: -0.5 ... domainEnd)
      .chartYScale(domain: 0 ... chartYMax)
      .chartXAxis {
        AxisMarks(values: tickValues) { value in
          AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
            .foregroundStyle(theme.separator.opacity(0.45))
          if let raw = value.as(Double.self),
            let label = series.tickLabel(for: Int(raw.rounded()))
          {
            AxisValueLabel {
              Text(label)
                .font(.system(size: 10))
                .foregroundStyle(theme.textMuted)
            }
          }
        }
      }
      .chartYAxis {
        AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
          AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
            .foregroundStyle(theme.separator.opacity(0.5))
          if let number = value.as(Double.self) {
            AxisValueLabel {
              Text(formatYAxisValue(number))
                .font(.system(size: 10).monospacedDigit())
                .foregroundStyle(theme.textMuted)
            }
          }
        }
      }
      .chartOverlay { proxy in
        GeometryReader { geometry in
          Color.clear
            .contentShape(Rectangle())
            .onContinuousHover { phase in
              switch phase {
              case .active(let location):
                guard let plotFrame = proxy.plotFrame else {
                  hoveredIndex = nil
                  return
                }
                let frame = geometry[plotFrame]
                let plotX = location.x - frame.origin.x
                guard plotX >= 0, plotX <= frame.width,
                  let rawValue = proxy.value(atX: plotX, as: Double.self)
                else {
                  hoveredIndex = nil
                  return
                }
                let clamped = min(max(Int(rawValue.rounded()), 0), series.buckets.count - 1)
                hoveredIndex = clamped
              case .ended:
                hoveredIndex = nil
              }
            }
        }
      }
    }
    .frame(height: 158)
  }

  private var footerSummaryStrip: some View {
    HStack(spacing: 14) {
      if let peak = series.peakBucket(for: metric) {
        footerStat(
          label: "Peak",
          value: "\(formatMetricValue(peak.value(for: metric))) (\(peak.detailLabel))"
        )
      }

      footerStat(
        label: series.granularity.averageLabel,
        value: formatMetricValue(series.averageValue(for: metric))
      )

      Spacer(minLength: 8)

      Text(
        "\(series.activeBucketCount) / \(series.buckets.count) active \(series.buckets.count == 1 ? series.granularity.singularUnit : series.granularity.pluralUnit)"
      )
      .font(.caption.monospacedDigit())
      .foregroundStyle(theme.textMuted)
    }
    .padding(.top, 2)
  }

  private func footerStat(label: String, value: String) -> some View {
    HStack(spacing: 4) {
      Text(label)
        .font(.caption)
        .foregroundStyle(theme.textMuted)
      Text(value)
        .font(.caption.weight(.medium).monospacedDigit())
        .foregroundStyle(theme.textPrimary)
        .lineLimit(1)
    }
  }

  private var emptyChartState: some View {
    VStack(spacing: 6) {
      Image(systemName: "chart.bar")
        .font(.system(size: 20, weight: .regular))
        .foregroundStyle(theme.textMuted.opacity(0.75))
      Text("No activity recorded in this range yet")
        .font(.callout.weight(.medium))
        .foregroundStyle(theme.textSecondary)
      Text("Send a message to see \(metric.rawValue.lowercased()) trends over time.")
        .font(.caption)
        .foregroundStyle(theme.textMuted)
    }
    .frame(maxWidth: .infinity)
    .frame(height: 158)
  }

  private var defaultSubtitle: String {
    if metric == .spend && !series.hasKnownSpend && series.hasAnyActivity {
      return "Hover bars to inspect · switch to Tokens or Requests when pricing is unavailable"
    }
    return "Hover any bar to inspect exact period totals"
  }

  private func hoverSummary(for bucket: MacAnalyticsTimeBucket) -> String {
    var parts = [bucket.detailLabel]
    if bucket.hasKnownCost {
      parts.append(macUsageFormatUSD(Decimal(bucket.costUSD)))
    }
    parts.append("\(macUsageCompactTokens(bucket.totalTokens)) tok")
    parts.append(macUsageRequestCountLabel(bucket.requestCount))
    return parts.joined(separator: " · ")
  }

  private func formatYAxisValue(_ value: Double) -> String {
    switch metric {
    case .spend:
      if value == 0 { return "$0" }
      if value < 0.01 { return String(format: "$%.3f", value) }
      if value < 1 { return String(format: "$%.2f", value) }
      if value < 100 { return String(format: "$%.1f", value) }
      return String(format: "$%.0f", value)
    case .tokens:
      return macUsageCompactTokens(Int(value.rounded()))
    case .requests:
      return Int(value.rounded()).formatted()
    }
  }

  private func formatMetricValue(_ value: Double) -> String {
    switch metric {
    case .spend:
      return macUsageFormatUSD(Decimal(value))
    case .tokens:
      return macUsageCompactTokens(Int(value.rounded()))
    case .requests:
      return value < 10 && value.truncatingRemainder(dividingBy: 1) != 0
        ? String(format: "%.1f", value)
        : Int(value.rounded()).formatted()
    }
  }
}

// MARK: - Stacked Proportional Bar & Palette

struct MacAnalyticsBarSegment: Identifiable {
  let id: String
  let label: String
  let value: Double
  let color: Color
}

struct MacAnalyticsProportionalBar: View {
  let segments: [MacAnalyticsBarSegment]
  var height: CGFloat = 8

  @Environment(\.macAppTheme) private var theme

  private var total: Double {
    segments.reduce(0) { $0 + max(0, $1.value) }
  }

  var body: some View {
    let nonZero = segments.filter { $0.value > 0 }
    GeometryReader { proxy in
      let usableTotal = total
      if usableTotal > 0, !nonZero.isEmpty {
        let gap: CGFloat = 1.5
        let totalSpacing = CGFloat(max(0, nonZero.count - 1)) * gap
        let availableWidth = max(0, proxy.size.width - totalSpacing)
        HStack(spacing: gap) {
          ForEach(nonZero) { segment in
            let fraction = segment.value / usableTotal
            RoundedRectangle(cornerRadius: height / 2, style: .continuous)
              .fill(segment.color)
              .frame(width: max(0, availableWidth * fraction))
          }
        }
      } else {
        Capsule(style: .continuous)
          .fill(theme.separator.opacity(0.45))
      }
    }
    .frame(height: height)
    .clipShape(Capsule(style: .continuous))
  }
}

enum MacAnalyticsPalette {
  @MainActor
  static func color(at index: Int, accent: Color) -> Color {
    let palette: [Color] = [
      accent,
      Color.teal,
      Color.indigo,
      Color.orange,
      Color.pink,
      Color.mint,
    ]
    return palette[index % palette.count]
  }
}
