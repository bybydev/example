import AppFoundation
import BYOKchatProviderCore
import Charts
import Foundation
import SwiftUI

// MARK: - Interactive Activity Trend Chart Card (iOS Touch Scrub)

struct UsageAnalyticsActivityChartCard: View {
  let series: UsageAnalyticsTimeSeries
  @Binding var metric: UsageAnalyticsChartMetric

  @Environment(\.appFoundationTheme) private var theme
  @State private var rawSelectedX: Double?

  private var selectedIndex: Int? {
    guard let rawSelectedX, !series.buckets.isEmpty else { return nil }
    return min(max(Int(rawSelectedX.rounded()), 0), series.buckets.count - 1)
  }

  private var selectedBucket: UsageAnalyticsTimeBucket? {
    guard let selectedIndex, series.buckets.indices.contains(selectedIndex) else { return nil }
    return series.buckets[selectedIndex]
  }

  private var chartYMax: Double {
    let peak = series.peakBucket(for: metric)?.value(for: metric) ?? 0
    return peak > 0 ? peak * 1.16 : 1
  }

  private var chartColor: Color {
    switch metric {
    case .spend: theme.accentColor
    case .tokens: .teal
    case .requests: .indigo
    }
  }

  var body: some View {
    UsageAnalyticsCardContainer {
      headerSection

      if series.buckets.isEmpty || !series.hasAnyActivity {
        emptyChartState
      } else {
        chartBody
        footerSummaryStrip
      }
    }
    .onChange(of: series.buckets.count) { _, _ in
      rawSelectedX = nil
    }
    .onChange(of: metric) { _, _ in
      rawSelectedX = nil
    }
  }

  private var headerSection: some View {
    VStack(alignment: .leading, spacing: 10) {
      VStack(alignment: .leading, spacing: 3) {
        HStack(spacing: 6) {
          Image(systemName: "chart.bar.xaxis")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(theme.accentColor)
          Text("Activity")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(theme.primaryForegroundColor)
          Text("· \(series.granularity.captionLabel)")
            .font(.caption)
            .foregroundStyle(theme.secondaryForegroundColor)
        }

        if let bucket = selectedBucket {
          Text(selectionSummary(for: bucket))
            .font(.caption.monospacedDigit())
            .foregroundStyle(theme.accentColor)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
        } else {
          Text(defaultSubtitle)
            .font(.caption)
            .foregroundStyle(theme.secondaryForegroundColor)
            .lineLimit(2)
        }
      }

      HStack(spacing: 3) {
        ForEach(UsageAnalyticsChartMetric.allCases) { option in
          let isSelected = metric == option
          Button {
            withAnimation(.easeOut(duration: 0.16)) {
              metric = option
            }
          } label: {
            Text(option.rawValue)
              .font(.caption.weight(isSelected ? .semibold : .medium))
              .foregroundStyle(isSelected ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
              .frame(maxWidth: .infinity)
              .frame(height: 28)
              .background(
                isSelected ? theme.elevatedSurfaceColor : Color.clear,
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
              )
              .overlay {
                if isSelected {
                  RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(theme.borderColor, lineWidth: 0.5)
                }
              }
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
      }
      .padding(3)
      .background(
        theme.backgroundColor.opacity(0.65),
        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
      )
      .overlay {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .strokeBorder(theme.borderColor.opacity(0.8), lineWidth: 0.5)
      }
    }
  }

  private var chartBody: some View {
    let domainEnd = Double(max(0, series.buckets.count - 1)) + 0.5
    let tickValues = series.axisTickIndices.map(Double.init)

    return GeometryReader { outer in
      let estimatedPlotWidth = max(120, outer.size.width - 44)
      let slotWidth = estimatedPlotWidth / CGFloat(max(1, series.buckets.count))
      let barWidth = max(4, min(24, slotWidth * 0.62))

      Chart {
        ForEach(series.buckets) { bucket in
          let value = bucket.value(for: metric)
          let isHighlighted = selectedIndex == bucket.index
          let isDimmed = selectedIndex != nil && !isHighlighted

          BarMark(
            x: .value("Period", Double(bucket.index)),
            y: .value(metric.rawValue, value),
            width: .fixed(barWidth)
          )
          .foregroundStyle(
            LinearGradient(
              colors: [
                chartColor.opacity(isDimmed ? 0.28 : (isHighlighted ? 1.0 : 0.92)),
                chartColor.opacity(isDimmed ? 0.12 : (isHighlighted ? 0.72 : 0.48)),
              ],
              startPoint: .top,
              endPoint: .bottom
            )
          )
          .cornerRadius(barWidth < 10 ? 2.5 : 4)
        }

        if let selectedBucket {
          RuleMark(x: .value("Selected", Double(selectedBucket.index)))
            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .foregroundStyle(theme.secondaryForegroundColor.opacity(0.55))
        }
      }
      .chartXScale(domain: -0.5 ... domainEnd)
      .chartYScale(domain: 0 ... chartYMax)
      .chartXSelection(value: $rawSelectedX)
      .chartXAxis {
        AxisMarks(values: tickValues) { value in
          AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
            .foregroundStyle(theme.borderColor.opacity(0.45))
          if let raw = value.as(Double.self),
            let label = series.tickLabel(for: Int(raw.rounded()))
          {
            AxisValueLabel {
              Text(label)
                .font(.caption2)
                .foregroundStyle(theme.secondaryForegroundColor)
            }
          }
        }
      }
      .chartYAxis {
        AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
          AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
            .foregroundStyle(theme.borderColor.opacity(0.5))
          if let number = value.as(Double.self) {
            AxisValueLabel {
              Text(formatYAxisValue(number))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(theme.secondaryForegroundColor)
            }
          }
        }
      }
      .sensoryFeedback(.selection, trigger: selectedIndex)
    }
    .frame(height: 164)
  }

  private var footerSummaryStrip: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 12) {
        if let peak = series.peakBucket(for: metric) {
          footerStat(
            label: "Peak",
            value: "\(formatMetricValue(peak.value(for: metric))) (\(peak.detailLabel))"
          )
        }

        Spacer(minLength: 8)

        footerStat(
          label: series.granularity.averageLabel,
          value: formatMetricValue(series.averageValue(for: metric))
        )
      }

      Text(
        "\(series.activeBucketCount) / \(series.buckets.count) active \(series.buckets.count == 1 ? series.granularity.singularUnit : series.granularity.pluralUnit)"
      )
      .font(.caption2.monospacedDigit())
      .foregroundStyle(theme.secondaryForegroundColor)
    }
    .padding(.top, 2)
  }

  private func footerStat(label: String, value: String) -> some View {
    HStack(spacing: 4) {
      Text(label)
        .font(.caption)
        .foregroundStyle(theme.secondaryForegroundColor)
      Text(value)
        .font(.caption.weight(.medium).monospacedDigit())
        .foregroundStyle(theme.primaryForegroundColor)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
  }

  private var emptyChartState: some View {
    VStack(spacing: 6) {
      Image(systemName: "chart.bar")
        .font(.title3)
        .foregroundStyle(theme.secondaryForegroundColor.opacity(0.75))
      Text("No activity recorded in this range yet")
        .font(.subheadline.weight(.medium))
        .foregroundStyle(theme.secondaryForegroundColor)
      Text("Send a message to see \(metric.rawValue.lowercased()) trends over time.")
        .font(.caption)
        .foregroundStyle(theme.secondaryForegroundColor.opacity(0.8))
        .multilineTextAlignment(.center)
    }
    .frame(maxWidth: .infinity)
    .frame(height: 150)
  }

  private var defaultSubtitle: String {
    if metric == .spend && !series.hasKnownSpend && series.hasAnyActivity {
      return "Drag across bars to inspect · switch to Tokens or Requests when pricing is unavailable"
    }
    return "Drag across bars to inspect exact period totals"
  }

  private func selectionSummary(for bucket: UsageAnalyticsTimeBucket) -> String {
    var parts = [bucket.detailLabel]
    if bucket.hasKnownCost {
      parts.append(usageFormatUSD(Decimal(bucket.costUSD)))
    }
    parts.append("\(usageCompactTokens(bucket.totalTokens)) tok")
    parts.append(usageRequestCountLabel(bucket.requestCount))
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
      return usageCompactTokens(Int(value.rounded()))
    case .requests:
      return Int(value.rounded()).formatted()
    }
  }

  private func formatMetricValue(_ value: Double) -> String {
    switch metric {
    case .spend:
      return usageFormatUSD(Decimal(value))
    case .tokens:
      return usageCompactTokens(Int(value.rounded()))
    case .requests:
      return value < 10 && value.truncatingRemainder(dividingBy: 1) != 0
        ? String(format: "%.1f", value)
        : Int(value.rounded()).formatted()
    }
  }
}

// MARK: - Stacked Proportional Bar & Palette

struct UsageAnalyticsBarSegment: Identifiable {
  let id: String
  let label: String
  let value: Double
  let color: Color
}

struct UsageAnalyticsProportionalBar: View {
  let segments: [UsageAnalyticsBarSegment]
  var height: CGFloat = 8

  @Environment(\.appFoundationTheme) private var theme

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
          .fill(theme.borderColor.opacity(0.55))
      }
    }
    .frame(height: height)
    .clipShape(Capsule(style: .continuous))
  }
}

enum UsageAnalyticsPalette {
  @MainActor
  static func color(at index: Int, accent: Color) -> Color {
    let palette: [Color] = [
      accent,
      .teal,
      .indigo,
      .orange,
      .pink,
      .mint,
    ]
    return palette[index % palette.count]
  }
}
