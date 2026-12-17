import AppFoundation
import SwiftUI

/// Theme-aware segmented control styled to match `AppFoundationTheme` surfaces and borders.
struct ThemedSegmentedControl<Option: Identifiable & Hashable, SegmentLabel: View>: View {
  let options: [Option]
  let selection: Option
  let segmentHeight: CGFloat
  let onSelect: (Option) -> Void
  let accessibilityLabel: ((Option, Bool) -> String)?
  let accessibilityHint: ((Option, Bool) -> String)?
  let label: (Option, Bool) -> SegmentLabel

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Namespace private var selectionNamespace

  init(
    options: [Option],
    selection: Option,
    segmentHeight: CGFloat = 34,
    onSelect: @escaping (Option) -> Void,
    accessibilityLabel: ((Option, Bool) -> String)? = nil,
    accessibilityHint: ((Option, Bool) -> String)? = nil,
    @ViewBuilder label: @escaping (Option, Bool) -> SegmentLabel
  ) {
    self.options = options
    self.selection = selection
    self.segmentHeight = segmentHeight
    self.onSelect = onSelect
    self.accessibilityLabel = accessibilityLabel
    self.accessibilityHint = accessibilityHint
    self.label = label
  }

  var body: some View {
    HStack(spacing: 4) {
      ForEach(options) { option in
        let isSelected = selection == option

        Button {
          onSelect(option)
        } label: {
          label(option, isSelected)
            .frame(maxWidth: .infinity)
            .frame(height: segmentHeight)
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .background {
              if isSelected {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                  .fill(theme.elevatedSurfaceColor)
                  .overlay {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                      .strokeBorder(theme.borderColor, lineWidth: 0.75)
                  }
                  .matchedGeometryEffect(id: "selection", in: selectionNamespace)
              }
            }
        }
        .buttonStyle(.plain)
        .zIndex(isSelected ? 0 : 1)
        .optionalAccessibilityLabel(accessibilityLabel?(option, isSelected))
        .optionalAccessibilityHint(accessibilityHint?(option, isSelected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    }
    .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: selection)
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

struct ThemedSegmentTextLabel: View {
  let title: String
  let isSelected: Bool
  let font: Font

  @Environment(\.appFoundationTheme) private var theme

  var body: some View {
    Text(title)
      .lineLimit(1)
      .minimumScaleFactor(0.85)
      .font(font.weight(isSelected ? .semibold : .medium))
      .foregroundStyle(isSelected ? theme.primaryForegroundColor : theme.secondaryForegroundColor)
  }
}

extension ThemedSegmentedControl where SegmentLabel == ThemedSegmentTextLabel {
  init(
    options: [Option],
    selection: Binding<Option>,
    segmentHeight: CGFloat = 34,
    font: Font = .footnote,
    title: @escaping (Option) -> String
  ) {
    self.init(
      options: options,
      selection: selection.wrappedValue,
      segmentHeight: segmentHeight,
      onSelect: { selection.wrappedValue = $0 }
    ) { option, isSelected in
      ThemedSegmentTextLabel(
        title: title(option),
        isSelected: isSelected,
        font: font
      )
    }
  }
}

private extension View {
  @ViewBuilder
  func optionalAccessibilityLabel(_ label: String?) -> some View {
    if let label {
      accessibilityLabel(label)
    } else {
      self
    }
  }

  @ViewBuilder
  func optionalAccessibilityHint(_ hint: String?) -> some View {
    if let hint {
      accessibilityHint(hint)
    } else {
      self
    }
  }
}
