import AppFoundation
import BYOKchatProviderCore
import Foundation
import SwiftUI

// MARK: - Card Containers & Range Selector

struct UsageAnalyticsCardContainer<Content: View>: View {
  @Environment(\.appFoundationTheme) private var theme
  @ViewBuilder let content: () -> Content

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      content()
    }
    .padding(14)
    .frame(maxWidth: .infinity, alignment: .topLeading)
    .background(
      theme.surfaceColor,
      in: RoundedRectangle(cornerRadius: 14, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 14, style: .continuous)
        .strokeBorder(theme.borderColor, lineWidth: 0.75)
    }
  }
}

struct UsageAnalyticsSectionCard<Content: View>: View {
  let title: String
  let symbol: String
  @ViewBuilder let content: () -> Content

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    UsageAnalyticsCardContainer {
      Label(title, systemImage: symbol)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(theme.primaryForegroundColor)
        .accessibilityAddTraits(.isHeader)

      content()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

struct UsageAnalyticsRangeBar: View {
  let selectedRange: UsageRange
  let hasPro: Bool
  let onSelect: (UsageRange) -> Void
  let onLockedSelect: (UsageRange) -> Void

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    HStack(spacing: 4) {
      ForEach(UsageRange.allCases) { value in
        let locked = value.requiresPro && !hasPro
        let selected = selectedRange == value

        Button {
          if locked {
            onLockedSelect(value)
          } else {
            onSelect(value)
          }
        } label: {
          HStack(spacing: 3) {
            Text(value.label)
              .lineLimit(1)
              .minimumScaleFactor(0.85)
            if locked {
              Image(systemName: "lock.fill")
                .font(.system(size: 9, weight: .semibold))
            }
          }
          .font(.caption.weight(selected ? .semibold : .medium))
          .foregroundStyle(
            selected
              ? theme.primaryForegroundColor
              : (locked
                ? theme.secondaryForegroundColor.opacity(0.68)
                : theme.secondaryForegroundColor)
          )
          .frame(maxWidth: .infinity)
          .frame(height: 32)
          .background(
            selected ? theme.elevatedSurfaceColor : Color.clear,
            in: RoundedRectangle(cornerRadius: 9, style: .continuous)
          )
          .overlay {
            if selected {
              RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(theme.borderColor, lineWidth: 0.75)
            }
          }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
          selected
            ? "Analytics date range, \(value.label)"
            : (locked ? "\(value.label), locked, requires BYOK Pro" : value.label)
        )
        .accessibilityHint(
          locked
            ? "Open BYOK Pro to unlock historical analytics."
            : "Show analytics for \(value.label)."
        )
        .accessibilityAddTraits(selected ? .isSelected : [])
      }
    }
    .padding(4)
    .background(
      theme.surfaceColor,
      in: RoundedRectangle(cornerRadius: 12, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 12, style: .continuous)
        .strokeBorder(theme.borderColor, lineWidth: 0.75)
    }
  }
}

// MARK: - Hero KPI Card

struct UsageAnalyticsHeroCard: View {
  let title: String
  let value: String
  let subtitle: String
  let symbol: String
  let tint: Color

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 5) {
        Image(systemName: symbol)
          .font(.caption2.weight(.semibold))
          .foregroundStyle(tint)
        Text(title.uppercased())
          .font(.caption2.weight(.semibold))
          .foregroundStyle(theme.secondaryForegroundColor)
          .lineLimit(1)
      }

      Text(value)
        .font(.system(size: 20, weight: .semibold, design: .rounded))
        .foregroundStyle(theme.primaryForegroundColor)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.72)

      Text(subtitle)
        .font(.caption2.monospacedDigit())
        .foregroundStyle(theme.secondaryForegroundColor)
        .lineLimit(1)
        .truncationMode(.tail)
    }
    .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
    .padding(12)
    .background(
      theme.surfaceColor,
      in: RoundedRectangle(cornerRadius: 14, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 14, style: .continuous)
        .strokeBorder(theme.borderColor, lineWidth: 0.75)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityAddTraits(.isStaticText)
    .accessibilityLabel(title)
    .accessibilityValue("\(value), \(subtitle)")
  }
}

// MARK: - Shared Token Mix Card

struct UsageAnalyticsTokenMixCard: View {
  let aggregate: ChatUsageAggregate

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    let cachedInput = min(max(0, aggregate.cachedInputTokens), max(0, aggregate.inputTokens))
    let freshInput = max(0, aggregate.inputTokens - cachedInput)
    let output = max(0, aggregate.outputTokens)
    let reasoning = max(0, aggregate.reasoningTokens)
    let totalVisual = Double(freshInput + cachedInput + output + reasoning)

    let segments: [UsageAnalyticsBarSegment] = [
      .init(id: "fresh-input", label: "Fresh Input", value: Double(freshInput), color: theme.accentColor),
      .init(id: "cached-input", label: "Cached Input", value: Double(cachedInput), color: .green),
      .init(id: "output", label: "Output", value: Double(output), color: .teal),
      .init(id: "reasoning", label: "Reasoning", value: Double(reasoning), color: .indigo),
    ]

    let cacheHitRate: Double? = aggregate.inputTokens > 0 && aggregate.cachedInputTokens > 0
      ? min(max(Double(aggregate.cachedInputTokens) / Double(aggregate.inputTokens), 0), 1)
      : nil

    UsageAnalyticsCardContainer {
      HStack(spacing: 8) {
        Label("Token Mix", systemImage: "square.stack.3d.up")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(theme.primaryForegroundColor)
          .accessibilityAddTraits(.isHeader)

        Spacer(minLength: 8)

        if let cacheHitRate {
          Text("\(usagePercent(cacheHitRate)) cache hit")
            .font(.caption2.weight(.semibold).monospacedDigit())
            .foregroundStyle(.green)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.green.opacity(0.14), in: Capsule())
        }
      }

      if aggregate.totalTokens == 0 && reasoning == 0 {
        Text("Input, cached, output, and reasoning token proportions appear here once replies are recorded.")
          .font(.footnote)
          .foregroundStyle(theme.secondaryForegroundColor)
          .padding(.vertical, 4)
      } else {
        UsageAnalyticsProportionalBar(segments: segments, height: 8)

        VStack(spacing: 8) {
          tokenMixRow(
            label: "Fresh Input",
            tokens: freshInput,
            share: totalVisual > 0 ? Double(freshInput) / totalVisual : 0,
            color: theme.accentColor
          )
          tokenMixRow(
            label: "Cached Input",
            tokens: cachedInput,
            share: totalVisual > 0 ? Double(cachedInput) / totalVisual : 0,
            color: .green
          )
          tokenMixRow(
            label: "Output",
            tokens: output,
            share: totalVisual > 0 ? Double(output) / totalVisual : 0,
            color: .teal
          )
          if reasoning > 0 {
            tokenMixRow(
              label: "Reasoning",
              tokens: reasoning,
              share: totalVisual > 0 ? Double(reasoning) / totalVisual : 0,
              color: .indigo
            )
          }
        }

        if aggregate.cacheWriteTokens > 0 || aggregate.toolCallCount > 0 {
          Divider()
            .overlay(theme.borderColor.opacity(0.6))

          HStack(spacing: 14) {
            if aggregate.cacheWriteTokens > 0 {
              compactBadgeStat(
                icon: "square.and.arrow.down",
                label: "Cache write",
                value: usageCompactTokens(aggregate.cacheWriteTokens)
              )
            }
            if aggregate.toolCallCount > 0 {
              compactBadgeStat(
                icon: "wrench.and.screwdriver",
                label: "Tool calls",
                value: aggregate.toolCallCount.formatted()
              )
            }
            Spacer(minLength: 0)
          }
        }
      }
    }
  }

  private func tokenMixRow(
    label: String,
    tokens: Int,
    share: Double,
    color: Color
  ) -> some View {
    HStack(spacing: 8) {
      Circle()
        .fill(color)
        .frame(width: 7, height: 7)
      Text(label)
        .font(.subheadline)
        .foregroundStyle(theme.secondaryForegroundColor)
      Spacer(minLength: 12)
      Text(usageCompactTokens(tokens))
        .font(.subheadline.weight(.medium).monospacedDigit())
        .foregroundStyle(theme.primaryForegroundColor)
      Text(usagePercent(share))
        .font(.caption.monospacedDigit())
        .foregroundStyle(theme.secondaryForegroundColor)
        .frame(width: 44, alignment: .trailing)
    }
  }

  private func compactBadgeStat(icon: String, label: String, value: String) -> some View {
    HStack(spacing: 5) {
      Image(systemName: icon)
        .font(.caption2)
        .foregroundStyle(theme.secondaryForegroundColor)
      Text(label)
        .font(.caption)
        .foregroundStyle(theme.secondaryForegroundColor)
      Text(value)
        .font(.caption.weight(.semibold).monospacedDigit())
        .foregroundStyle(theme.primaryForegroundColor)
    }
  }
}

// MARK: - Shared Performance & Reliability Card

struct UsageAnalyticsPerformanceCard: View {
  let performance: TelemetryPerformanceAggregate
  let failures: [TelemetryFailureBreakdown]
  var includeToolAndMCP: Bool = true
  var singleRequestAware: Bool = false
  @Binding var showAllErrors: Bool

  @Environment(\.appFoundationTheme) private var theme

  private var hasTelemetryActivity: Bool {
    performance.providerRequestCount > 0
      || performance.toolCallCount > 0
      || performance.mcpRequestCount > 0
  }

  var body: some View {
    let isSingleRequest = singleRequestAware && performance.providerRequestCount <= 1
    let showPercentiles = !singleRequestAware || performance.providerRequestCount >= 5
    let hasAnyTelemetry = hasTelemetryActivity || performance.hasLatencyOrSpeedMetrics || !failures.isEmpty

    UsageAnalyticsCardContainer {
      HStack(spacing: 8) {
        Label("Performance & Reliability", systemImage: "waveform.path.ecg")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(theme.primaryForegroundColor)
          .accessibilityAddTraits(.isHeader)

        Spacer(minLength: 8)

        if let rate = performance.providerSuccessRate {
          let tint: Color = rate >= 0.98 ? .green : (rate >= 0.9 ? .orange : .red)
          Text("\(usagePercent(rate)) ok")
            .font(.caption2.weight(.semibold).monospacedDigit())
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.14), in: Capsule())
        }
      }

      if !hasAnyTelemetry {
        Text("Send a few messages to start collecting local latency, speed, and reliability metrics.")
          .font(.footnote)
          .foregroundStyle(theme.secondaryForegroundColor)
          .padding(.vertical, 4)
      } else {
        if performance.providerRequestCount > 0 {
          let healthSegments: [UsageAnalyticsBarSegment] = [
            .init(id: "ok", label: "Succeeded", value: Double(performance.providerSuccessCount), color: .green),
            .init(id: "fail", label: "Failed", value: Double(performance.providerFailureCount), color: .red),
            .init(id: "cancel", label: "Cancelled", value: Double(performance.providerCancelledCount), color: theme.secondaryForegroundColor.opacity(0.45)),
          ]

          VStack(alignment: .leading, spacing: 6) {
            UsageAnalyticsProportionalBar(segments: healthSegments, height: 7)

            HStack(spacing: 12) {
              healthCountPill(label: "OK", count: performance.providerSuccessCount, color: .green)
              if performance.providerFailureCount > 0 {
                healthCountPill(label: "Failed", count: performance.providerFailureCount, color: .red)
              }
              if performance.providerCancelledCount > 0 {
                healthCountPill(label: "Cancelled", count: performance.providerCancelledCount, color: theme.secondaryForegroundColor)
              }
              Spacer(minLength: 0)
            }
          }
        }

        if performance.hasLatencyOrSpeedMetrics {
          latencyStrip(isSingleRequest: isSingleRequest, showPercentiles: showPercentiles)
        }

        if includeToolAndMCP && (performance.toolCallCount > 0 || performance.mcpRequestCount > 0) {
          Divider()
            .overlay(theme.borderColor.opacity(0.6))

          VStack(spacing: 6) {
            if performance.toolCallCount > 0 {
              UsageAnalyticsLabeledRow(
                "Tools (\(performance.toolCallCount.formatted()))",
                value: "\(usagePercent(performance.toolSuccessRate)) ok"
                  + (performance.toolFailureCount > 0 ? " · \(performance.toolFailureCount) err" : "")
                  + (performance.toolCancelledCount > 0 ? " · \(performance.toolCancelledCount) cancelled" : "")
              )
            }
            if performance.mcpRequestCount > 0 {
              UsageAnalyticsLabeledRow(
                "MCP Requests",
                value: "\(performance.mcpRequestCount.formatted())"
                  + (performance.mcpFailureCount > 0 ? " · \(performance.mcpFailureCount) failed" : "")
              )
            }
          }
        }

        if !failures.isEmpty {
          Divider()
            .overlay(theme.borderColor.opacity(0.6))

          let displayed = showAllErrors ? failures : Array(failures.prefix(4))
          VStack(alignment: .leading, spacing: 8) {
            Text("Recent Error Codes")
              .font(.caption.weight(.semibold))
              .foregroundStyle(theme.secondaryForegroundColor)

            ForEach(displayed) { failure in
              HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                  Text(usageErrorTitle(failure.errorCode))
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(theme.primaryForegroundColor)
                    .lineLimit(1)
                  Text(
                    "\(usageCategoryTitle(failure.category)) · \(failure.classification.replacingOccurrences(of: "_", with: " "))"
                  )
                  .font(.caption2)
                  .foregroundStyle(theme.secondaryForegroundColor)
                }
                Spacer(minLength: 8)
                Text(failure.count.formatted())
                  .font(.caption.weight(.semibold).monospacedDigit())
                  .foregroundStyle(.orange)
              }
            }

            if failures.count > 4 {
              Button {
                showAllErrors.toggle()
              } label: {
                Text(showAllErrors ? "Show fewer errors" : "Show all \(failures.count) error codes")
                  .font(.caption.weight(.medium))
                  .foregroundStyle(theme.accentColor)
              }
              .buttonStyle(.plain)
            }

            Text("Only stable, privacy-safe error codes are shown. Provider response text and request content are never stored in analytics.")
              .font(.caption2)
              .foregroundStyle(theme.secondaryForegroundColor.opacity(0.85))
              .fixedSize(horizontal: false, vertical: true)
          }
        }

        if performance.providerRequestCount > 0 || performance.mcpRequestCount > 0 {
          Text(
            includeToolAndMCP && performance.mcpRequestCount > 0
              ? "Provider success rate excludes user cancellations. Expected MCP legacy-protocol fallback is not counted as an MCP failure."
              : "Provider success rate excludes user cancellations."
          )
          .font(.caption2)
          .foregroundStyle(theme.secondaryForegroundColor.opacity(0.85))
          .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
  }

  private func latencyStrip(isSingleRequest: Bool, showPercentiles: Bool) -> some View {
    let ttftTile = latencyTile(
      title: isSingleRequest ? "TTFT" : "Median TTFT",
      value: usageDuration(performance.medianTTFTMilliseconds),
      footnote: showPercentiles ? performance.p95TTFTMilliseconds.map { "P95 \(usageDuration($0))" } : nil
    )
    let durationTile = latencyTile(
      title: isSingleRequest ? "Duration" : "Median Dur.",
      value: usageDuration(performance.medianDurationMilliseconds),
      footnote: showPercentiles ? performance.p95DurationMilliseconds.map { "P95 \(usageDuration($0))" } : nil
    )
    let speedTile = latencyTile(
      title: isSingleRequest ? "Speed" : "Median Speed",
      value: usageRate(performance.medianOutputTokensPerSecond),
      footnote: nil
    )

    return ViewThatFits(in: .horizontal) {
      HStack(alignment: .top, spacing: 8) {
        ttftTile
        durationTile
        speedTile
      }

      LazyVGrid(
        columns: [
          GridItem(.flexible(), spacing: 8, alignment: .top),
          GridItem(.flexible(), spacing: 8, alignment: .top),
        ],
        spacing: 8
      ) {
        ttftTile
        durationTile
        speedTile
      }
    }
  }

  private func healthCountPill(label: String, count: Int, color: Color) -> some View {
    HStack(spacing: 4) {
      Circle()
        .fill(color)
        .frame(width: 6, height: 6)
      Text("\(count.formatted()) \(label)")
        .font(.caption.monospacedDigit())
        .foregroundStyle(theme.secondaryForegroundColor)
    }
  }

  private func latencyTile(title: String, value: String, footnote: String?) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(title)
        .font(.caption2.weight(.medium))
        .foregroundStyle(theme.secondaryForegroundColor)
        .lineLimit(1)
      Text(value)
        .font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit())
        .foregroundStyle(theme.primaryForegroundColor)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
      if let footnote {
        Text(footnote)
          .font(.caption2.monospacedDigit())
          .foregroundStyle(theme.secondaryForegroundColor)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
    }
    .padding(.horizontal, 9)
    .padding(.vertical, 8)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      theme.backgroundColor.opacity(0.65),
      in: RoundedRectangle(cornerRadius: 9, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: 9, style: .continuous)
        .strokeBorder(theme.borderColor.opacity(0.75), lineWidth: 0.5)
    }
  }
}

// MARK: - Rows, Unavailable States & Budget Sheet

struct UsageAnalyticsLabeledRow: View {
  let title: String
  let value: String

  @Environment(\.appFoundationTheme) private var theme

  init(_ title: String, value: String) {
    self.title = title
    self.value = value
  }

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Text(title)
        .foregroundStyle(theme.secondaryForegroundColor)
      Spacer(minLength: 12)
      Text(value)
        .foregroundStyle(theme.primaryForegroundColor)
        .monospacedDigit()
    }
    .font(.subheadline)
  }
}

struct UsageAnalyticsRankedRow: View {
  let title: String
  let aggregate: ChatUsageAggregate
  let performance: TelemetryPerformanceAggregate
  let share: Double
  let tint: Color

  @Environment(\.appFoundationTheme) private var theme

  private var hasSavedMessages: Bool {
    aggregate.assistantMessageCount > 0
  }

  private var secondaryLine: String {
    var parts: [String] = []
    if hasSavedMessages {
      parts.append("\(usageCompactTokens(aggregate.totalTokens)) tok")
      parts.append(usageRequestCountLabel(aggregate.modelRequestCount))
    } else if performance.providerRequestCount > 0 {
      parts.append(usageRequestCountLabel(performance.providerRequestCount))
    }
    if let ttft = performance.medianTTFTMilliseconds {
      parts.append("\(usageDuration(ttft)) TTFT")
    }
    if let speed = performance.medianOutputTokensPerSecond {
      parts.append(usageRate(speed))
    }
    return parts.joined(separator: " · ")
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Circle()
          .fill(tint)
          .frame(width: 7, height: 7)

        Text(title)
          .font(.subheadline.weight(.medium))
          .foregroundStyle(theme.primaryForegroundColor)
          .lineLimit(1)
          .truncationMode(.tail)

        Spacer(minLength: 8)

        Text(
          hasSavedMessages || performance.providerRequestCount == 0
            ? usageAggregateCostText(aggregate)
            : "—"
        )
        .font(.subheadline.weight(.semibold).monospacedDigit())
        .foregroundStyle(theme.primaryForegroundColor)
        .lineLimit(1)

        if share > 0 {
          Text(usagePercent(share))
            .font(.caption2.monospacedDigit())
            .foregroundStyle(theme.secondaryForegroundColor)
            .frame(width: 36, alignment: .trailing)
        }
      }

      if !secondaryLine.isEmpty {
        Text(secondaryLine)
          .font(.caption2.monospacedDigit())
          .foregroundStyle(theme.secondaryForegroundColor)
          .lineLimit(1)
          .padding(.leading, 15)
      }
    }
    .padding(.vertical, 8)
  }
}

struct UsageAnalyticsTopChatRow: View {
  let item: ConversationUsageBreakdown
  let share: Double
  var showChevron: Bool = true

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      HStack(alignment: .center, spacing: 8) {
        Text(item.title)
          .font(.subheadline.weight(.medium))
          .foregroundStyle(theme.primaryForegroundColor)
          .lineLimit(1)
          .truncationMode(.tail)

        Spacer(minLength: 8)

        Text(usageAggregateCostText(item.aggregate))
          .font(.subheadline.weight(.semibold).monospacedDigit())
          .foregroundStyle(theme.primaryForegroundColor)
          .lineLimit(1)

        if showChevron {
          Image(systemName: "chevron.right")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(theme.secondaryForegroundColor)
        }
      }

      HStack(spacing: 8) {
        Text(
          "\(usageCompactTokens(item.aggregate.totalTokens)) tok · \(usageRequestCountLabel(item.aggregate.modelRequestCount))"
        )
        .font(.caption2.monospacedDigit())
        .foregroundStyle(theme.secondaryForegroundColor)
        .lineLimit(1)

        Spacer(minLength: 8)

        if share > 0 {
          GeometryReader { proxy in
            ZStack(alignment: .leading) {
              Capsule()
                .fill(theme.borderColor.opacity(0.55))
              Capsule()
                .fill(theme.accentColor.opacity(0.8))
                .frame(width: max(3, proxy.size.width * share))
            }
          }
          .frame(width: 56, height: 4)
        }
      }
    }
    .padding(.vertical, 8)
    .contentShape(Rectangle())
  }
}

struct UsageAnalyticsUnavailableCard: View {
  let isDisabled: Bool
  let retryAction: () -> Void

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    UsageAnalyticsSectionCard(title: "Performance Data Unavailable", symbol: "exclamationmark.triangle") {
      VStack(alignment: .leading, spacing: 10) {
        Text("Local telemetry could not be read. Saved usage and spend remain available.")
          .font(.footnote)
          .foregroundStyle(theme.secondaryForegroundColor)

        Button("Retry", action: retryAction)
          .buttonStyle(.borderedProminent)
          .controlSize(.small)
          .disabled(isDisabled)
      }
    }
  }
}

struct UsageAnalyticsBudgetEditorSheet: View {
  @Binding var monthlyBudgetUSD: Double
  @Binding var budgetWarningFraction: Double

  @Environment(\.dismiss) private var dismiss
  @Environment(\.appFoundationTheme) private var theme
  @State private var draftBudgetText = ""
  @State private var draftWarningFraction = 0.8

  private var parsedBudgetUSD: Double? {
    let trimmed = draftBudgetText.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { return 0 }
    let normalized = trimmed
      .replacingOccurrences(of: "$", with: "")
      .replacingOccurrences(of: ",", with: ".")
    guard let value = Double(normalized), value.isFinite, value >= 0 else { return nil }
    return (value * 100).rounded() / 100
  }

  var body: some View {
    NavigationStack {
      Form {
        Section {
          HStack(spacing: 8) {
            Text("Monthly limit (USD)")
            Spacer()
            Text("$")
              .foregroundStyle(theme.secondaryForegroundColor)
            TextField("0", text: $draftBudgetText)
              .keyboardType(.decimalPad)
              .multilineTextAlignment(.trailing)
              .monospacedDigit()
              .frame(width: 110)
          }

          Picker("Warn at", selection: $draftWarningFraction) {
            Text("50%").tag(0.5)
            Text("75%").tag(0.75)
            Text("80%").tag(0.8)
            Text("90%").tag(0.9)
          }
        } footer: {
          Text("Local warning only; does not set provider spending caps or track usage in other apps.")
        }

        if monthlyBudgetUSD > 0 {
          Section {
            Button("Remove Monthly Limit", role: .destructive) {
              monthlyBudgetUSD = 0
              dismiss()
            }
          }
        }
      }
      .navigationTitle("Monthly Budget")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Cancel") { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Save") {
            if let value = parsedBudgetUSD {
              monthlyBudgetUSD = value
              budgetWarningFraction = draftWarningFraction
              dismiss()
            }
          }
          .disabled(parsedBudgetUSD == nil)
        }
      }
      .onAppear {
        draftBudgetText = monthlyBudgetUSD > 0
          ? monthlyBudgetUSD.formatted(.number.precision(.fractionLength(0...2)).grouping(.never))
          : ""
        draftWarningFraction = budgetWarningFraction
      }
    }
    .presentationDetents([.medium])
  }
}

// MARK: - Skeleton Loading Views

private struct UsageAnalyticsSkeletonPulse: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isPulsing = false

  func body(content: Content) -> some View {
    content
      .opacity(reduceMotion ? 0.72 : (isPulsing ? 0.88 : 0.48))
      .onAppear {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 1.05).repeatForever(autoreverses: true)) {
          isPulsing = true
        }
      }
  }
}

private struct UsageAnalyticsSkeletonBar: View {
  let width: CGFloat?
  let height: CGFloat
  var opacity: CGFloat = 0.09

  init(width: CGFloat? = nil, height: CGFloat, opacity: CGFloat = 0.09) {
    self.width = width
    self.height = height
    self.opacity = opacity
  }

  var body: some View {
    Capsule(style: .continuous)
      .fill(Color.primary.opacity(opacity))
      .frame(maxWidth: width ?? .infinity, minHeight: height, maxHeight: height)
  }
}

struct UsageAnalyticsOverviewSkeleton: View {
  let subtitle: String

  @Environment(\.appFoundationTheme) private var theme

  private static let heroColumns = [
    GridItem(.flexible(), spacing: 10, alignment: .top),
    GridItem(.flexible(), spacing: 10, alignment: .top),
  ]
  private static let barHeights: [CGFloat] = [36, 62, 48, 86, 70, 104, 66, 92, 54, 110]

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(subtitle)
        .font(.caption)
        .foregroundStyle(theme.secondaryForegroundColor)

      VStack(alignment: .leading, spacing: 14) {
        LazyVGrid(columns: Self.heroColumns, spacing: 10) {
          ForEach(0..<4, id: \.self) { index in
            VStack(alignment: .leading, spacing: 9) {
              UsageAnalyticsSkeletonBar(width: 58, height: 9, opacity: 0.08)
              UsageAnalyticsSkeletonBar(width: index == 0 ? 86 : 68, height: 19, opacity: 0.12)
              UsageAnalyticsSkeletonBar(width: 96, height: 9, opacity: 0.07)
            }
            .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
            .padding(12)
            .background(theme.surfaceColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
              RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(theme.borderColor.opacity(0.8), lineWidth: 0.75)
            }
          }
        }

        UsageAnalyticsCardContainer {
          UsageAnalyticsSkeletonBar(width: 120, height: 12, opacity: 0.11)
          UsageAnalyticsSkeletonBar(height: 28, opacity: 0.08)
          HStack(alignment: .bottom, spacing: 8) {
            ForEach(Array(Self.barHeights.enumerated()), id: \.offset) { _, height in
              RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Color.primary.opacity(0.08))
                .frame(maxWidth: .infinity)
                .frame(height: height)
            }
          }
          .frame(height: 140, alignment: .bottom)
        }

        sectionSkeleton(rowCount: 4)
      }
      .modifier(UsageAnalyticsSkeletonPulse())
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Loading analytics overview")
  }

  private func sectionSkeleton(rowCount: Int) -> some View {
    UsageAnalyticsCardContainer {
      UsageAnalyticsSkeletonBar(width: 116, height: 12, opacity: 0.11)
      VStack(spacing: 10) {
        ForEach(0..<rowCount, id: \.self) { index in
          HStack {
            UsageAnalyticsSkeletonBar(width: index.isMultiple(of: 2) ? 130 : 104, height: 10, opacity: 0.08)
            Spacer(minLength: 16)
            UsageAnalyticsSkeletonBar(width: index.isMultiple(of: 2) ? 56 : 68, height: 10, opacity: 0.10)
          }
        }
      }
    }
  }
}

struct UsageAnalyticsConversationSkeleton: View {
  @Environment(\.appFoundationTheme) private var theme

  private static let heroColumns = [
    GridItem(.flexible(), spacing: 10, alignment: .top),
    GridItem(.flexible(), spacing: 10, alignment: .top),
  ]

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      LazyVGrid(columns: Self.heroColumns, spacing: 10) {
        ForEach(0..<4, id: \.self) { _ in
          VStack(alignment: .leading, spacing: 9) {
            UsageAnalyticsSkeletonBar(width: 58, height: 9, opacity: 0.08)
            UsageAnalyticsSkeletonBar(width: 74, height: 19, opacity: 0.12)
            UsageAnalyticsSkeletonBar(width: 92, height: 9, opacity: 0.07)
          }
          .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
          .padding(12)
          .background(theme.surfaceColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
          .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
              .strokeBorder(theme.borderColor.opacity(0.8), lineWidth: 0.75)
          }
        }
      }

      UsageAnalyticsCardContainer {
        UsageAnalyticsSkeletonBar(width: 110, height: 12, opacity: 0.11)
        UsageAnalyticsSkeletonBar(height: 8, opacity: 0.09)
        UsageAnalyticsSkeletonBar(width: 180, height: 10, opacity: 0.07)
      }

      UsageAnalyticsCardContainer {
        UsageAnalyticsSkeletonBar(width: 130, height: 12, opacity: 0.11)
        UsageAnalyticsSkeletonBar(height: 8, opacity: 0.09)
        UsageAnalyticsSkeletonBar(width: 210, height: 10, opacity: 0.07)
      }
    }
    .modifier(UsageAnalyticsSkeletonPulse())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Loading conversation analytics")
  }
}
