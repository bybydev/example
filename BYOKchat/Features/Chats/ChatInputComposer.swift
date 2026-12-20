import AppFoundation
import BYOKVoiceInput
import BYOKchatProviderCore
import Foundation
import SwiftUI
import UIKit

enum ChatComposerActivity: Equatable {
  case idle
  case generating
  case creating

  var isBusy: Bool {
    self != .idle
  }
}

struct ChatComposerWebSearchControl {
  let isEnabled: Binding<Bool>
  let isSupported: Bool
  let subtitle: String

  var isActive: Bool {
    isSupported && isEnabled.wrappedValue
  }
}

enum ChatComposerLayoutPolicy {
  static let textOnlyVisibleLineCap = 6
  static let attachmentVisibleLineCap = 3
  static let maxAttachmentCount = 8
  static let maxAttachmentByteCount = 20 * 1_024 * 1_024
  static let maxTotalAttachmentByteCount = 40 * 1_024 * 1_024

  static func visibleTextLineCap(hasAttachments: Bool) -> Int {
    hasAttachments ? attachmentVisibleLineCap : textOnlyVisibleLineCap
  }

  static func shouldUseCompact(
    isFocused: Bool,
    draftIsEmpty: Bool,
    hasAttachments: Bool,
    activity: ChatComposerActivity,
    isVoiceInputActive: Bool = false
  ) -> Bool {
    !isFocused && draftIsEmpty && !hasAttachments && activity == .idle && !isVoiceInputActive
  }

  /// Auto-scroll to the bottom only when appending text at the end of the draft,
  /// never when editing or deleting earlier lines in a multiline message.
  static func shouldScrollToBottomOnDraftChange(oldDraft: String, newDraft: String) -> Bool {
    guard newDraft.count > oldDraft.count else { return false }
    return newDraft.hasPrefix(oldDraft)
  }

  static func attachmentValidationError(
    existing: [ChatAttachment],
    additions: [ChatAttachment]
  ) -> String? {
    let combined = existing + additions
    guard Set(combined.map(\.id)).count == combined.count else {
      return "This attachment is already in the message."
    }
    guard combined.count <= maxAttachmentCount else {
      return "A message can include at most \(maxAttachmentCount) attachments."
    }
    guard combined.allSatisfy({ $0.byteCount > 0 }) else {
      return "Empty files cannot be attached."
    }
    guard combined.allSatisfy({ $0.byteCount <= maxAttachmentByteCount }) else {
      return "Each attachment must be no larger than 20 MB."
    }
    guard combined.reduce(0, { $0 + $1.byteCount }) <= maxTotalAttachmentByteCount else {
      return "Attachments in one message cannot exceed 40 MB total."
    }
    return nil
  }
}

struct ChatComposer: View {
  @Binding var draft: String
  let attachments: [ChatAttachment]
  let activity: ChatComposerActivity
  let isImportingAttachments: Bool
  let canSend: Bool
  let targetSummary: String
  let targetDetails: String
  let openTarget: () -> Void
  /// Presents direct camera capture. Hidden from the menu when nil.
  var takePhoto: (() -> Void)?
  let pickPhoto: () -> Void
  let pickFile: () -> Void
  /// Presents the attach-from-library picker. Hidden from the menu when nil.
  var pickFromLibrary: (() -> Void)?
  /// Presents the reusable prompts picker. Hidden from the menu when nil.
  var openPrompts: (() -> Void)?
  /// Presents the chat tools sheet. Hidden from the menu when nil.
  var openTools: (() -> Void)?
  /// Built-in web search toggle surfaced in the `+` menu and expanded composer pill row.
  var webSearch: ChatComposerWebSearchControl? = nil
  /// Active MCP tool count surfaced in the `+` menu and expanded composer pill row.
  var activeToolCount: Int = 0
  let projectFiles: [ProjectFile]
  let attachProjectFile: (ProjectFile) -> Void
  let removeAttachment: (String) -> Void
  let send: () -> Void
  let stop: (() -> Void)?
  var voiceSessionScope: ConversationID? = nil

  @Environment(\.appFoundationTheme) private var theme
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.scenePhase) private var scenePhase
  @FocusState private var isEditorFocused: Bool
  @State private var measuredContentHeight: CGFloat = 0
  @State private var voiceController = VoiceInputController()
  @State private var isRecordingPulseExpanded = false
  @ScaledMetric(relativeTo: .body) private var messageLineHeight: CGFloat = 22
  @ScaledMetric(relativeTo: .body) private var compactContentHeight: CGFloat = 50
  @ScaledMetric(relativeTo: .body) private var minimumExpandedContentHeight: CGFloat = 54

  private static let textAnchor = "chat-composer-text"

  init(
    draft: Binding<String>,
    attachments: [ChatAttachment],
    activity: ChatComposerActivity,
    isImportingAttachments: Bool = false,
    canSend: Bool,
    targetSummary: String,
    targetDetails: String,
    openTarget: @escaping () -> Void,
    takePhoto: (() -> Void)? = nil,
    pickPhoto: @escaping () -> Void,
    pickFile: @escaping () -> Void,
    pickFromLibrary: (() -> Void)? = nil,
    openPrompts: (() -> Void)? = nil,
    openTools: (() -> Void)? = nil,
    webSearch: ChatComposerWebSearchControl? = nil,
    activeToolCount: Int = 0,
    projectFiles: [ProjectFile] = [],
    attachProjectFile: @escaping (ProjectFile) -> Void = { _ in },
    removeAttachment: @escaping (String) -> Void,
    send: @escaping () -> Void,
    stop: (() -> Void)? = nil,
    voiceSessionScope: ConversationID? = nil
  ) {
    _draft = draft
    self.attachments = attachments
    self.activity = activity
    self.isImportingAttachments = isImportingAttachments
    self.canSend = canSend
    self.targetSummary = targetSummary
    self.targetDetails = targetDetails
    self.openTarget = openTarget
    self.takePhoto = takePhoto
    self.pickPhoto = pickPhoto
    self.pickFile = pickFile
    self.pickFromLibrary = pickFromLibrary
    self.openPrompts = openPrompts
    self.openTools = openTools
    self.webSearch = webSearch
    self.activeToolCount = activeToolCount
    self.projectFiles = projectFiles
    self.attachProjectFile = attachProjectFile
    self.removeAttachment = removeAttachment
    self.send = send
    self.stop = stop
    self.voiceSessionScope = voiceSessionScope
  }

  init(
    draft: Binding<String>,
    attachments: [ChatAttachment],
    isGenerating: Bool,
    isImportingAttachments: Bool = false,
    canSend: Bool,
    conversation: ChatConversation,
    providers: ProviderManagementModel,
    starterBadgeText: String? = nil,
    openChatSettings: @escaping () -> Void,
    takePhoto: (() -> Void)? = nil,
    pickPhoto: @escaping () -> Void,
    pickFile: @escaping () -> Void,
    pickFromLibrary: (() -> Void)? = nil,
    openPrompts: (() -> Void)? = nil,
    openTools: (() -> Void)? = nil,
    webSearch: ChatComposerWebSearchControl? = nil,
    activeToolCount: Int = 0,
    projectFiles: [ProjectFile] = [],
    attachProjectFile: @escaping (ProjectFile) -> Void = { _ in },
    removeAttachment: @escaping (String) -> Void,
    send: @escaping () -> Void,
    stop: @escaping () -> Void
  ) {
    _draft = draft
    self.attachments = attachments
    activity = isGenerating ? .generating : .idle
    self.isImportingAttachments = isImportingAttachments
    self.canSend = canSend

    let isStarterPreview = StarterPreviewTarget.isStarterConversation(conversation)
    if isStarterPreview {
      let badge = starterBadgeText ?? "Free"
      targetSummary = "\(StarterPreviewTarget.modelDisplayName) · \(badge)"
      targetDetails = "\(StarterPreviewTarget.providerDisplayName) · \(StarterPreviewTarget.modelDisplayName) · \(badge)"
    } else {
      let account = providers.accounts.first { $0.id == conversation.accountID }
      let model = providers.models(for: conversation.accountID, includeHidden: true)
        .first { $0.model.id == conversation.modelID }?.model
      let providerName = providers.provider(for: conversation.providerID)?.displayName
        ?? account?.label
        ?? conversation.providerID.rawValue

      let capabilities = providers.capabilities(
        accountID: conversation.accountID, modelID: conversation.modelID
      )
      targetSummary = ComposerTargetLabelFormatter.make(
        providerID: conversation.providerID,
        providerName: providerName,
        modelName: model?.displayName ?? conversation.modelID.rawValue,
        modelID: conversation.modelID.rawValue,
        supportedParameters: model?.supportedParameters ?? [],
        reasoning: conversation.options.reasoning,
        capabilities: capabilities
      )
      let reasoningDetail = capabilities.reasoning.label(for: conversation.options.reasoning)
      targetDetails = [
        account?.label ?? providerName,
        model?.displayName ?? conversation.modelID.rawValue,
        reasoningDetail,
      ].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    openTarget = openChatSettings
    self.takePhoto = takePhoto
    self.pickPhoto = pickPhoto
    self.pickFile = pickFile
    self.pickFromLibrary = pickFromLibrary
    self.openPrompts = openPrompts
    self.openTools = openTools
    self.webSearch = webSearch
    self.activeToolCount = activeToolCount
    self.projectFiles = projectFiles
    self.attachProjectFile = attachProjectFile
    self.removeAttachment = removeAttachment
    self.send = send
    self.stop = stop
    self.voiceSessionScope = conversation.id
  }

  private var normalizedDraft: String {
    draft.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var canSubmit: Bool {
    activity == .idle
      && !isImportingAttachments
      && !voiceController.isActive
      && canSend
      && (!normalizedDraft.isEmpty || !attachments.isEmpty)
  }

  private var canStartVoiceInput: Bool {
    activity != .creating
      && !isImportingAttachments
      && !voiceController.isActive
  }

  private var canAddMoreAttachments: Bool {
    activity != .creating
      && !isImportingAttachments
      && !voiceController.isActive
      && attachments.count < ChatComposerLayoutPolicy.maxAttachmentCount
  }

  private var canOpenOptionsMenu: Bool {
    activity != .creating
      && !isImportingAttachments
      && !voiceController.isActive
      && (canAddMoreAttachments || openPrompts != nil || openTools != nil || webSearch != nil)
  }

  private var isWebSearchActive: Bool {
    webSearch?.isActive == true
  }

  private var showsCapabilityPills: Bool {
    !isCompact && !voiceController.isActive && (isWebSearchActive || activeToolCount > 0)
  }

  private var hasTopStrip: Bool {
    showsCapabilityPills || !attachments.isEmpty
  }

  private var isCompact: Bool {
    ChatComposerLayoutPolicy.shouldUseCompact(
      isFocused: isEditorFocused,
      draftIsEmpty: draft.isEmpty,
      hasAttachments: !attachments.isEmpty,
      activity: activity,
      isVoiceInputActive: voiceController.isActive
    )
  }

  private var isShowingVoiceErrorAlert: Binding<Bool> {
    Binding(
      get: { voiceController.phase.failure != nil },
      set: { isPresented in
        if !isPresented {
          voiceController.dismissError()
        }
      }
    )
  }

  private var composerBorderColor: Color {
    if voiceController.isRecording {
      return theme.accentColor.opacity(0.65)
    }
    return theme.borderColor
  }

  private var textHeightCap: CGFloat {
    let lineCount = ChatComposerLayoutPolicy.visibleTextLineCap(
      hasAttachments: !attachments.isEmpty
    )
    let textHeight = CGFloat(lineCount) * messageLineHeight
    let topPadding: CGFloat = hasTopStrip ? 4 : 10
    return topPadding + textHeight + 4
  }

  private var isContentScrollable: Bool {
    measuredContentHeight > textHeightCap + 1
  }

  private var contentViewportHeight: CGFloat {
    if isCompact {
      return max(50, compactContentHeight)
    }

    let minHeight = hasTopStrip
      ? max(48, minimumExpandedContentHeight - 6)
      : max(54, minimumExpandedContentHeight)
    return min(
      max(measuredContentHeight, minHeight),
      textHeightCap
    )
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if showsCapabilityPills {
        capabilityPillStrip
          .padding(.top, 7)
      }

      if !attachments.isEmpty {
        ChatAttachmentStrip(
          attachments: attachments,
          presentation: .composer,
          removeAttachment: removeAttachment,
          takePhoto: takePhoto,
          pickPhoto: pickPhoto,
          pickFile: pickFile,
          pickFromLibrary: pickFromLibrary,
          projectFiles: projectFiles,
          attachProjectFile: attachProjectFile,
          maxAttachments: ChatComposerLayoutPolicy.maxAttachmentCount,
          isImportingAttachments: isImportingAttachments
        )
        .padding(.horizontal, 10)
        .padding(.top, showsCapabilityPills ? 6 : 9)
      }

      contentViewport

      if !isCompact {
        if voiceController.isActive {
          voiceRecordingControls
        } else {
          bottomControls
        }
      }
    }
    .foregroundStyle(theme.primaryForegroundColor)
    .background(theme.elevatedSurfaceColor, in: composerShape)
    .clipShape(composerShape)
    .overlay(
      composerShape.stroke(
        composerBorderColor,
        lineWidth: voiceController.isRecording ? 1.1 : 0.65
      )
    )
    .shadow(color: theme.appearance.shadow.color, radius: 14, y: 6)
    .padding(.horizontal, 14)
    .padding(.top, 6)
    .padding(.bottom, 8)
    .animation(.snappy(duration: 0.2), value: isCompact)
    .animation(.snappy(duration: 0.2), value: voiceController.phase)
    .onChange(of: scenePhase) { _, newPhase in
      if newPhase != .active {
        voiceController.handleInterruption()
      }
    }
    .onChange(of: voiceSessionScope) { _, _ in
      voiceController.handleInterruption()
    }
    .onDisappear {
      isEditorFocused = false
      voiceController.handleInterruption()
    }
    .alert(
      voiceController.phase.failure?.alertTitle ?? "Voice Input Unavailable",
      isPresented: isShowingVoiceErrorAlert,
      presenting: voiceController.phase.failure
    ) { error in
      if error.isPermissionError {
        Button("Open Settings") {
          voiceController.dismissError()
          VoiceInputController.openPrivacySettings(for: error)
        }
        Button("Cancel", role: .cancel) {
          voiceController.dismissError()
        }
      } else {
        Button("Try Again") {
          voiceController.dismissError()
          startVoiceInput()
        }
        Button("OK", role: .cancel) {
          voiceController.dismissError()
        }
      }
    } message: { error in
      Text(error.localizedDescription)
    }
  }

  private var contentViewport: some View {
    ScrollViewReader { proxy in
      ScrollView(.vertical) {
        messageField
          .padding(.leading, isCompact ? 54 : 14)
          .padding(.trailing, isCompact ? 54 : 14)
          .padding(.top, hasTopStrip ? 4 : (isCompact ? 5 : 10))
          .padding(.bottom, isCompact ? 5 : 4)
          .id(Self.textAnchor)
          .background(
            GeometryReader { geometry in
              Color.clear.preference(
                key: ChatComposerContentHeightKey.self,
                value: geometry.size.height
              )
            }
          )
          .frame(maxWidth: .infinity, minHeight: contentViewportHeight, alignment: .topLeading)
          .background {
            if !isEditorFocused && !draft.isEmpty && !voiceController.isActive {
              Color.clear
                .contentShape(Rectangle())
                .onTapGesture {
                  isEditorFocused = true
                }
                .accessibilityHidden(true)
            }
          }
      }
      .scrollIndicators(isContentScrollable ? .visible : .hidden)
      .scrollDisabled(!isContentScrollable)
      .scrollBounceBehavior(.basedOnSize)
      .frame(height: contentViewportHeight)
      .overlay {
        if !isEditorFocused && draft.isEmpty && !voiceController.isActive {
          Color.clear
            .contentShape(Rectangle())
            .onTapGesture {
              isEditorFocused = true
            }
            .accessibilityHidden(true)
        }
      }
      .overlay(alignment: .center) {
        if isCompact {
          compactControls
        }
      }
      .onPreferenceChange(ChatComposerContentHeightKey.self) { height in
        measuredContentHeight = height
      }
      .onChange(of: draft) { oldValue, newValue in
        if ChatComposerLayoutPolicy.shouldScrollToBottomOnDraftChange(
          oldDraft: oldValue,
          newDraft: newValue
        ) {
          scrollToTextIfNeeded(proxy)
        }
      }
      .onChange(of: attachments.count) { oldCount, newCount in
        if newCount > oldCount {
          scrollToTextIfNeeded(proxy)
        }
      }
    }
  }

  private var messageField: some View {
    TextField(
      "",
      text: $draft,
      prompt: Text(voiceController.isRecording ? "Listening…" : "Message…")
        .foregroundStyle(theme.secondaryForegroundColor.opacity(0.75)),
      axis: .vertical
    )
      .font(.body)
      .foregroundStyle(theme.primaryForegroundColor)
      .tint(theme.accentColor)
      .lineLimit(1...)
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, minHeight: max(40, compactContentHeight - 10), alignment: .leading)
      .focused($isEditorFocused)
      .disabled(voiceController.isActive)
      .accessibilityLabel("Message")
  }

  private var compactControls: some View {
    HStack(spacing: 6) {
      optionsButton
      Spacer(minLength: 8)
      voiceInputButton(isCompactSlot: true)
    }
    .padding(.horizontal, 10)
    .padding(.vertical, 5)
  }

  private var bottomControls: some View {
    HStack(spacing: 6) {
      optionsButton
      targetButton
        .layoutPriority(-1)
      Spacer(minLength: 8)
      voiceInputButton(isCompactSlot: false)
      sendButton
    }
    .padding(.horizontal, 10)
    .padding(.bottom, 8)
  }

  private var voiceRecordingControls: some View {
    HStack(spacing: 10) {
      Button(action: cancelVoiceInput) {
        Image(systemName: "xmark")
          .font(.system(size: 14, weight: .semibold))
          .foregroundStyle(theme.secondaryForegroundColor)
          .frame(width: 38, height: 38)
          .background(
            colorScheme == .light ? theme.backgroundColor : theme.surfaceColor,
            in: Circle()
          )
      }
      .buttonStyle(.plain)
      .accessibilityLabel("Cancel voice input")

      Spacer(minLength: 4)

      voiceStatusView

      Spacer(minLength: 4)

      Button(action: commitVoiceInput) {
        Group {
          if voiceController.phase == .finalizing {
            ProgressView()
              .controlSize(.small)
              .tint(voiceConfirmForeground)
          } else {
            Image(systemName: "checkmark")
              .font(.system(size: 15, weight: .bold))
          }
        }
        .frame(width: 40, height: 40)
        .background(theme.accentColor, in: Circle())
        .foregroundStyle(voiceConfirmForeground)
      }
      .buttonStyle(.plain)
      .disabled(voiceController.phase == .finalizing)
      .accessibilityLabel(voiceController.phase == .finalizing ? "Finalizing voice input" : "Done speaking")
    }
    .padding(.horizontal, 10)
    .padding(.bottom, 8)
  }

  @ViewBuilder
  private var voiceStatusView: some View {
    switch voiceController.phase {
    case .requestingPermission:
      HStack(spacing: 8) {
        ProgressView()
          .controlSize(.small)
        Text("Starting microphone…")
          .font(.footnote.weight(.medium))
          .foregroundStyle(theme.secondaryForegroundColor)
      }
    case .preparingModel:
      HStack(spacing: 8) {
        ProgressView()
          .controlSize(.small)
        Text("Preparing on-device speech…")
          .font(.footnote.weight(.medium))
          .foregroundStyle(theme.secondaryForegroundColor)
      }
    case .finalizing:
      HStack(spacing: 8) {
        ProgressView()
          .controlSize(.small)
        Text("Finalizing…")
          .font(.footnote.weight(.medium))
          .foregroundStyle(theme.secondaryForegroundColor)
      }
    case .recording:
      HStack(spacing: 10) {
        HStack(spacing: 6) {
          Circle()
            .fill(Color.red)
            .frame(width: 8, height: 8)
            .scaleEffect(isRecordingPulseExpanded ? 1.18 : 0.85)
            .opacity(isRecordingPulseExpanded ? 1 : 0.55)
            .onAppear {
              withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) {
                isRecordingPulseExpanded = true
              }
            }
            .onDisappear {
              isRecordingPulseExpanded = false
            }
          Text(voiceController.formattedElapsed)
            .font(.footnote.weight(.semibold).monospacedDigit())
            .foregroundStyle(theme.primaryForegroundColor)
        }
        VoiceWaveformView(
          levels: voiceController.audioLevels,
          tint: theme.accentColor,
          barWidth: 2.5,
          barSpacing: 2.5,
          minBarHeight: 3,
          maxBarHeight: 16
        )
      }
      .accessibilityElement(children: .combine)
      .accessibilityLabel("Recording voice input, \(voiceController.formattedElapsed)")
    case .idle, .failed:
      EmptyView()
    }
  }

  private func voiceInputButton(isCompactSlot: Bool) -> some View {
    Button(action: startVoiceInput) {
      Image(systemName: "mic.fill")
        .font(.system(size: isCompactSlot ? 16 : 15, weight: .semibold))
        .foregroundStyle(theme.secondaryForegroundColor)
        .opacity(canStartVoiceInput ? 1 : 0.45)
        .frame(width: isCompactSlot ? 40 : 38, height: isCompactSlot ? 40 : 38)
        .background(
          isCompactSlot
            ? (colorScheme == .light ? theme.backgroundColor : theme.surfaceColor)
            : Color.clear,
          in: Circle()
        )
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .disabled(!canStartVoiceInput)
    .accessibilityLabel("Voice input")
    .accessibilityHint("Double-tap to dictate your message.")
  }

  private var voiceConfirmForeground: Color {
    colorScheme == .light ? Color.white : theme.backgroundColor
  }

  private func startVoiceInput() {
    guard canStartVoiceInput else { return }
    isEditorFocused = false
    voiceController.dismissError()
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    voiceController.start(
      currentDraft: draft,
      onDraftChange: { updated in
        draft = updated
      }
    )
  }

  private func commitVoiceInput() {
    UIImpactFeedbackGenerator(style: .light).impactOccurred()
    voiceController.stopAndCommit()
  }

  private func cancelVoiceInput() {
    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    voiceController.cancel()
  }

  private var capabilityPillBackground: Color {
    colorScheme == .light ? theme.elevatedSurfaceColor : theme.surfaceColor
  }

  private var capabilityPillBorder: Color {
    colorScheme == .light
      ? theme.borderColor.opacity(0.70)
      : theme.accentColor.opacity(0.32)
  }

  private var capabilityPillStrip: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        if isWebSearchActive, let webSearch {
          webSearchPill(webSearch)
        }
        if activeToolCount > 0 {
          toolsPill
        }
      }
      .padding(.horizontal, 10)
      .padding(.vertical, 3)
    }
  }

  private func webSearchPill(_ webSearch: ChatComposerWebSearchControl) -> some View {
    HStack(spacing: 2) {
      Button {
        isEditorFocused = false
        openTools?()
      } label: {
        HStack(spacing: 5) {
          Image(systemName: "globe")
            .font(.system(size: 12.5, weight: .semibold))
          Text("Web Search")
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
        }
        .foregroundStyle(theme.accentColor)
        .frame(height: 30)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .disabled(activity.isBusy || openTools == nil)
      .accessibilityLabel("Web Search active")
      .accessibilityHint("Double-tap to open chat tools.")

      Button {
        webSearch.isEnabled.wrappedValue = false
      } label: {
        Image(systemName: "xmark")
          .font(.system(size: 10, weight: .bold))
          .foregroundStyle(theme.accentColor.opacity(0.85))
          .frame(width: 22, height: 26)
          .contentShape(Circle())
      }
      .buttonStyle(.plain)
      .disabled(activity.isBusy)
      .accessibilityLabel("Turn off Web Search")
    }
    .padding(.leading, 11)
    .padding(.trailing, 5)
    .frame(height: 30)
    .background(capabilityPillBackground, in: Capsule())
    .overlay(Capsule().stroke(capabilityPillBorder, lineWidth: 0.65))
    .shadow(
      color: colorScheme == .light ? Color.black.opacity(0.06) : .clear,
      radius: 4,
      y: 1.5
    )
    .opacity(activity.isBusy ? 0.5 : 1)
  }

  private var toolsPill: some View {
    Button {
      isEditorFocused = false
      openTools?()
    } label: {
      HStack(spacing: 5) {
        Image(systemName: "wrench.and.screwdriver")
          .font(.system(size: 12, weight: .semibold))
        Text("Tools · \(activeToolCount)")
          .font(.system(size: 13, weight: .semibold).monospacedDigit())
          .lineLimit(1)
      }
      .foregroundStyle(theme.accentColor)
      .padding(.horizontal, 11)
      .frame(height: 30)
      .background(capabilityPillBackground, in: Capsule())
      .overlay(Capsule().stroke(capabilityPillBorder, lineWidth: 0.65))
      .shadow(
        color: colorScheme == .light ? Color.black.opacity(0.06) : .clear,
        radius: 4,
        y: 1.5
      )
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .disabled(activity.isBusy || openTools == nil)
    .opacity(activity.isBusy ? 0.5 : 1)
    .accessibilityLabel("Tools, \(activeToolCount) active")
    .accessibilityHint("Double-tap to configure chat tools.")
  }

  private var composerShape: RoundedRectangle {
    RoundedRectangle(cornerRadius: 28, style: .continuous)
  }

  private var optionsButton: some View {
    Menu {
      if let takePhoto {
        Button("Camera", systemImage: "camera", action: takePhoto)
          .disabled(!canAddMoreAttachments)
      }
      Button("Photo", systemImage: "photo", action: pickPhoto)
        .disabled(!canAddMoreAttachments)
      Button("File", systemImage: "doc", action: pickFile)
        .disabled(!canAddMoreAttachments)
      if let pickFromLibrary {
        Button("From Library", systemImage: "books.vertical", action: pickFromLibrary)
          .disabled(!canAddMoreAttachments)
      }
      if !projectFiles.isEmpty {
        let attachedIDs = Set(attachments.map(\.id))
        Menu("Project Files", systemImage: "folder.badge.plus") {
          ForEach(projectFiles) { file in
            let isAttached = attachedIDs.contains(file.id)
            Button {
              attachProjectFile(file)
            } label: {
              if isAttached {
                Label(file.filename, systemImage: "checkmark")
              } else {
                Text(file.filename)
              }
            }
            .disabled(isAttached || !canAddMoreAttachments)
          }
        }
        .disabled(!canAddMoreAttachments)
      }
      if openPrompts != nil || openTools != nil || webSearch != nil {
        Divider()
        if let openPrompts {
          Button("Prompts", systemImage: "text.bubble", action: openPrompts)
        }
        if let webSearch {
          Toggle(isOn: webSearch.isEnabled) {
            Text("Web Search")
            Text(webSearch.subtitle)
            Image(systemName: "globe")
          }
          .disabled(!webSearch.isSupported || activity.isBusy)
        }
        if let openTools {
          Button(
            activeToolCount > 0 ? "Tools · \(activeToolCount)" : "Tools",
            systemImage: "wrench.and.screwdriver",
            action: openTools
          )
        }
      }
    } label: {
      Group {
        if isImportingAttachments {
          ProgressView()
            .controlSize(.small)
            .tint(theme.primaryForegroundColor)
        } else {
          Image(systemName: "plus")
            .font(.system(size: 21, weight: .regular))
            .foregroundStyle(theme.primaryForegroundColor)
            .opacity(canOpenOptionsMenu ? 1 : 0.45)
        }
      }
      .frame(width: 38, height: 38)
      .contentShape(Circle())
    }
    .disabled(!canOpenOptionsMenu)
    .accessibilityLabel(isImportingAttachments ? "Importing attachments" : "Add attachment or prompt")
    .accessibilityHint(
      attachments.count >= ChatComposerLayoutPolicy.maxAttachmentCount && openPrompts == nil
        ? "Maximum of \(ChatComposerLayoutPolicy.maxAttachmentCount) attachments reached."
        : ""
    )
  }

  private var targetButton: some View {
    Button {
      isEditorFocused = false
      openTarget()
    } label: {
      HStack(spacing: 3) {
        Text(targetSummary)
          .lineLimit(1)
          .minimumScaleFactor(0.82)
        Image(systemName: "chevron.down")
          .font(.system(size: 7, weight: .semibold))
      }
      .font(.system(size: 12.5, weight: .medium))
      .foregroundStyle(theme.secondaryForegroundColor)
      .padding(.horizontal, 4)
      .frame(height: 38)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(activity.isBusy)
    .accessibilityLabel("Model and reasoning")
    .accessibilityValue(targetDetails)
    .accessibilityHint("Double-tap to change provider, model, or reasoning.")
  }

  private var sendButton: some View {
    Button {
      switch activity {
      case .idle:
        send()
        isEditorFocused = false
      case .generating:
        stop?()
        isEditorFocused = false
      case .creating:
        break
      }
    } label: {
      Group {
        switch activity {
        case .idle:
          Image(systemName: "arrow.up")
            .font(.system(size: 15, weight: .bold))
        case .generating:
          Image(systemName: "stop.fill")
            .font(.system(size: 15, weight: .bold))
        case .creating:
          ProgressView()
            .controlSize(.small)
            .tint(sendButtonForeground)
        }
      }
      .frame(width: 40, height: 40)
      .background(sendButtonBackground, in: Circle())
      .foregroundStyle(sendButtonForeground)
    }
    .buttonStyle(.plain)
    .disabled(
      activity == .creating
        || (activity == .idle && !canSubmit)
        || (activity == .generating && stop == nil)
    )
    .accessibilityLabel(sendButtonAccessibilityLabel)
  }

  private var sendButtonBackground: Color {
    if activity == .generating || canSubmit {
      return theme.accentColor
    }
    return colorScheme == .light ? theme.backgroundColor : theme.surfaceColor
  }

  private var sendButtonForeground: Color {
    if activity == .generating || canSubmit {
      return colorScheme == .light ? Color.white : theme.backgroundColor
    }
    return theme.secondaryForegroundColor
  }

  private var sendButtonAccessibilityLabel: String {
    switch activity {
    case .idle: "Send message"
    case .generating: "Stop generation"
    case .creating: "Creating chat"
    }
  }

  private func scrollToTextIfNeeded(_ proxy: ScrollViewProxy) {
    guard isEditorFocused || voiceController.isActive else { return }
    Task { @MainActor in
      await Task.yield()
      proxy.scrollTo(Self.textAnchor, anchor: .bottom)
    }
  }
}

typealias ChatInputComposer = ChatComposer

private struct ChatComposerContentHeightKey: PreferenceKey {
  static let defaultValue: CGFloat = 0

  static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
    value = max(value, nextValue())
  }
}

enum ComposerTargetLabelFormatter {
  /// Families worth showing in the chip without an extra provider abbreviation.
  /// Only match the beginning of the model name, not an arbitrary substring.
  private static let recognizableFamilies = [
    "gpt", "o1", "o3", "o4", "claude", "sonnet", "opus", "haiku",
    "gemini", "deepseek", "glm", "qwen", "llama", "muse", "mistral", "codestral",
    "devstral", "magistral", "ministral", "grok", "kimi",
    "nemotron", "phi", "command r", "minimax",
  ]

  static func make(
    providerID: ProviderID,
    providerName: String,
    modelName: String,
    modelID: String,
    supportedParameters: Set<String>,
    reasoning: ReasoningOptions?,
    capabilities: ResolvedModelCapabilities? = nil
  ) -> String {
    let source = modelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
      ? modelID
      : modelName
    let model = compactModelName(source, providerID: providerID, providerName: providerName)
    let modelLabel: String
    if providerID == BuiltInProviders.deepSeekID,
       model != "DeepSeek" && !model.lowercased().hasPrefix("deepseek ") {
      // The stripped "V4.1 Flash" alone isn't identifiable: "DS" is compact
      // and preserves who made the model, even when the API returns hyphenated IDs.
      modelLabel = "DS \(model)"
    } else if isRecognizable(model) {
      // GPT, Claude, Gemini, Llama, etc. already identify the model family.
      modelLabel = model
    } else {
      let provider = shortProviderName(providerID: providerID, displayName: providerName)
      modelLabel = provider.isEmpty ? model : "\(provider) · \(model)"
    }

    let control = capabilities?.reasoning ?? ModelCapabilityResolver.resolve(
      kind: ProviderKind.allCases.first { $0.defaultProviderID == providerID } ?? .openAICompatible,
      modelID: ModelID(rawValue: modelID)
    ).reasoning
    let effort = reasoningLabel(reasoning, control: control)
    return effort.isEmpty ? modelLabel : "\(modelLabel) · \(effort)"
  }

  /// Server-safe analytics version of the composer target label.
  static func analyticsDimension(
    providerID: ProviderID,
    providerName: String,
    modelName: String,
    modelID: String,
    supportedParameters: Set<String>,
    reasoning: ReasoningOptions?,
    capabilities: ResolvedModelCapabilities? = nil
  ) -> String? {
    let label = make(
      providerID: providerID,
      providerName: providerName,
      modelName: modelName,
      modelID: modelID,
      supportedParameters: supportedParameters,
      reasoning: reasoning,
      capabilities: capabilities
    )
    let sanitized = label
      .replacingOccurrences(of: " · ", with: "-")
      .filter { $0.isASCII && ($0.isLetter || $0.isNumber || "-_.:/+".contains($0)) }
    guard let first = sanitized.first, first.isLetter || first.isNumber else { return nil }
    return String(sanitized.prefix(64))
  }

  private static func compactModelName(
    _ value: String, providerID: ProviderID, providerName: String
  ) -> String {
    var text = value.trimmingCharacters(in: .whitespacesAndNewlines)

    // Some catalogs expose "vendor/model-id" as the display name itself.
    // The vendor is still represented by the actual model family below.
    if !text.contains(where: \.isWhitespace), text.contains("/") {
      text = String(text.split(separator: "/").last ?? Substring(text))
    }

    // Fireworks model slugs encode decimal points as "p" between digits (e.g. "v4p1", "5p3", "3p8").
    if providerID == BuiltInProviders.fireworksID {
      text = text.replacingOccurrences(
        of: #"(?<=\d)p(?=\d)"#,
        with: ".",
        options: .regularExpression
      )
    }

    // Normalize model-ID separators but preserve the familiar "GPT-5.x" and "GLM-5.x" spellings.
    text = text.replacingOccurrences(of: "_", with: " ")
    if text.lowercased().hasPrefix("gpt-") {
      text = "GPT-" + String(text.dropFirst(4)).replacingOccurrences(of: "-", with: " ")
    } else if text.lowercased().hasPrefix("glm-") {
      text = "GLM-" + String(text.dropFirst(4)).replacingOccurrences(of: "-", with: " ")
    } else {
      text = text.replacingOccurrences(of: "-", with: " ")
    }
    text = collapseWhitespace(text)

    // Strip vendor metadata, not the distinctive model family. On OpenRouter,
    // for example, "Claude" or "DeepSeek" must remain in the visible name.
    for prefix in [
      "Google DeepMind", "Alibaba Cloud", "Meta AI", "Mistral AI", "Moonshot AI", "Zhipu AI",
      "OpenAI", "Anthropic", "Google", "Meta", "Alibaba", "NVIDIA", "Moonshot", "Zhipu", "Z.ai",
    ] {
      if let stripped = removingPrefix(text, prefix) {
        text = stripped
        break
      }
    }
    if providerID == BuiltInProviders.deepSeekID,
       let stripped = removingPrefix(text, "DeepSeek") {
      text = stripped
    } else if providerID == BuiltInProviders.anthropicID,
              let stripped = removingPrefix(text, "Claude") {
      text = stripped
    }

    // Custom endpoints may repeat the configured provider label in the model.
    let normalizedProviderName = collapseWhitespace(
      providerName
        .replacingOccurrences(of: "_", with: " ")
        .replacingOccurrences(of: "-", with: " ")
    )
    if !isRecognizable(normalizedProviderName),
       let stripped = removingPrefix(text, normalizedProviderName) {
      text = stripped
    }

    text = canonicalizeFamilyWords(text)
    return collapseWhitespace(text).isEmpty ? value : collapseWhitespace(text)
  }

  private static func canonicalizeFamilyWords(_ value: String) -> String {
    // Discovered IDs are often lowercased and hyphenated; apply canonical case
    // only to known family tokens, leaving version numbers and suffixes intact.
    let familyNames: [String: String] = [
      "claude": "Claude", "sonnet": "Sonnet", "opus": "Opus", "haiku": "Haiku",
      "gemini": "Gemini", "deepseek": "DeepSeek", "glm": "GLM", "gpt": "GPT", "gpt-oss": "GPT-OSS",
      "qwen": "Qwen", "qwq": "QwQ",
      "llama": "Llama", "muse": "Muse", "wonder": "Wonder", "spark": "Spark", "ember": "Ember",
      "contributor": "Contributor", "mistral": "Mistral", "codestral": "Codestral",
      "devstral": "Devstral", "magistral": "Magistral", "ministral": "Ministral", "grok": "Grok",
      "kimi": "Kimi", "nemotron": "Nemotron", "phi": "Phi", "minimax": "MiniMax",
      "flash": "Flash", "flashx": "FlashX", "air": "Air", "airx": "AirX",
      "pro": "Pro", "max": "Max", "plus": "Plus", "highspeed": "Highspeed",
      "mini": "Mini", "nano": "Nano",
      "turbo": "Turbo", "lite": "Lite", "preview": "Preview", "instant": "Instant",
      "instruct": "Instruct", "reasoner": "Reasoner", "coder": "Coder",
      "chat": "Chat", "thinking": "Thinking", "sol": "Sol",
    ]
    return value.split(separator: " ").map { piece in
      let token = String(piece)
      if let styled = familyNames[token.lowercased()] { return styled }
      if token.lowercased().hasPrefix("qwen"), token.dropFirst(4).first?.isNumber == true {
        return "Qwen " + String(token.dropFirst(4))
      }
      if token.hasPrefix("GLM-"), token.hasSuffix("v"),
        let beforeV = token.dropLast().last, beforeV.isNumber
      {
        return String(token.dropLast()) + "V"
      }
      if token.first?.lowercased() == "v", token.dropFirst().first?.isNumber == true {
        return "V" + String(token.dropFirst())
      }
      if token.first?.lowercased() == "k", token.dropFirst().first?.isNumber == true {
        return "K" + String(token.dropFirst())
      }
      if token.first?.lowercased() == "m", token.dropFirst().first?.isNumber == true {
        return "M" + String(token.dropFirst())
      }
      return token
    }.joined(separator: " ")
  }

  private static func removingPrefix(_ value: String, _ prefix: String) -> String? {
    guard !prefix.isEmpty,
      let match = value.range(of: prefix, options: [.anchored, .caseInsensitive])
    else { return nil }
    let suffix = String(value[match.upperBound...])
    guard let first = suffix.first, first.isWhitespace || first == ":" else { return nil }
    let trimmed = suffix.trimmingCharacters(in: .whitespacesAndNewlines)
      .trimmingCharacters(in: CharacterSet(charactersIn: ": "))
    return trimmed.isEmpty ? nil : trimmed
  }

  private static func isRecognizable(_ model: String) -> Bool {
    let lower = model.lowercased()
    return recognizableFamilies.contains { family in
      guard lower.hasPrefix(family) else { return false }
      let remainder = lower.dropFirst(family.count)
      return remainder.isEmpty || remainder.first?.isWhitespace == true
        || remainder.first == "-" || remainder.first?.isNumber == true
    }
  }

  /// Defaults are deliberately absent: they do not need precious composer
  /// width. Explicit Off/effort/budget still distinguish actual user choices.
  private static func reasoningLabel(
    _ reasoning: ReasoningOptions?, control: ModelReasoningControl
  ) -> String {
    guard let reasoning, let options = control.normalize(reasoning) else { return "" }
    if options.enabled == false { return "Off" }

    var parts: [String] = []
    if let effort = options.effort {
      switch effort {
      case .minimal: parts.append("Min")
      case .low: parts.append("Low")
      case .medium: parts.append("Med")
      case .high: parts.append("High")
      case .xhigh: parts.append("X-High")
      case .max: parts.append("Max")
      }
    }
    if let tokens = options.maxTokens {
      parts.append(tokens == -1 ? "Auto" : compactBudget(tokens))
    }
    if parts.isEmpty { return "On" }
    return parts.joined(separator: " · ")
  }

  private static func compactBudget(_ tokens: Int) -> String {
    guard tokens >= 1_000 else { return "\(tokens)" }
    if tokens % 1_000 == 0 { return "\(tokens / 1_000)K" }
    let kilo = Double(tokens) / 1_000
    if kilo < 1.05 { return "1K" }
    return String(format: "%.1fK", kilo)
  }

  private static func shortProviderName(providerID: ProviderID, displayName: String) -> String {
    switch providerID {
    case BuiltInProviders.openRouterID: return "OR"
    case BuiltInProviders.vercelAIID: return "Vercel"
    case BuiltInProviders.nvidiaID: return "NV"
    case BuiltInProviders.deepSeekID: return "DS"
    case BuiltInProviders.metaID: return "Meta"
    case BuiltInProviders.zAIID: return "Z.ai"
    case BuiltInProviders.moonshotID: return "Moonshot"
    case BuiltInProviders.minimaxID: return "MiniMax"
    case BuiltInProviders.qwenID: return "Qwen"
    case BuiltInProviders.mistralID: return "Mistral"
    case BuiltInProviders.groqID: return "Groq"
    case BuiltInProviders.togetherID: return "Together"
    case BuiltInProviders.fireworksID: return "Fireworks"
    case BuiltInProviders.anthropicID: return "Anthropic"
    case BuiltInProviders.geminiID: return "Gemini"
    case BuiltInProviders.ollamaID: return "Ollama"
    case BuiltInProviders.lmStudioID: return "LM Studio"
    default:
      let words = displayName
        .split(whereSeparator: { $0.isWhitespace || $0 == "-" || $0 == "_" })
        .map(String.init)
      if words.count > 1 {
        let initials = words.prefix(3).compactMap(\.first).map(String.init).joined().uppercased()
        if !initials.isEmpty { return initials }
      }
      if displayName.count <= 7 { return displayName }
      return String(displayName.prefix(4))
    }
  }

  private static func collapseWhitespace(_ value: String) -> String {
    value.split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }
}
