import SwiftUI

/// One of the editor's four setting cards.
enum WorkspaceSetting {
  case browserProfile, hotkey, switchBehavior, windowLayout

  var title: String {
    switch self {
    case .browserProfile: "Browser Profile"
    case .hotkey: "Hotkey"
    case .switchBehavior: "When Opening This Workspace"
    case .windowLayout: "Window Layout"
    }
  }
}

/// The editor's Workspace Settings: a header that expands to the four setting cards and, while
/// collapsed, says what is wrong in them.
struct WorkspaceSettingsSection: View {
  @Binding var workspace: Workspace
  let hub: Hub
  let browsers: [DetectedBrowser]
  let columns: Int
  let scrollTo: (WorkspaceSetting) -> Void

  @State private var isExpanded = false
  @FocusState private var focusedSetting: WorkspaceSetting?

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      header
      if isExpanded {
        cards
      } else {
        if let layoutSave = hub.layoutSave, layoutSave.workspace == workspace.id {
          Text(WindowLayoutCard.savedMessage(layoutSave))
            .font(.callout)
            .foregroundStyle(.secondaryText)
            .padding(.horizontal, 14)
        }
        ForEach(problems, id: \.setting) { problem in
          HStack(spacing: 12) {
            Label(problem.message, systemImage: "exclamationmark.triangle")
              .font(.callout)
              .labelStyle(.warning)
              .frame(maxWidth: .infinity, alignment: .leading)
            Button("Go to Setting") { show(problem.setting) }
              .buttonStyle(.bordered)
              .accessibilityLabel(Text(verbatim: "Go to \(problem.setting.title)"))
          }
          .padding(.horizontal, 14)
        }
      }
    }
  }

  private var header: some View {
    Button {
      isExpanded.toggle()
    } label: {
      HStack(spacing: 10) {
        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
          .font(.callout.weight(.semibold))
          .foregroundStyle(.secondaryText)
          // One width for both symbols, so the title stays put.
          .frame(width: 12)
        Text("Workspace Settings")
          .font(.title3.weight(.semibold))
        Spacer()
        Text(Self.summary(workspace, default: hub.settings.switchBehavior))
          .font(.callout)
          .foregroundStyle(.secondaryText)
      }
      .lineLimit(1)
      .padding(.vertical, 12)
      .padding(.horizontal, 14)
      .contentShape(.rect(cornerRadius: 14))
    }
    .buttonStyle(.plain)
    .cardBackground(cornerRadius: 14)
    .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
  }

  private var cards: some View {
    CardRows(spacing: 14, columns: columns) {
      BrowserProfileCard(
        browserProfile: $workspace.browserProfile, hub: hub, browsers: browsers,
        isProfileMissing: Self.isProfileMissing(workspace, failures: hub.openFailures),
        focusedSetting: $focusedSetting
      )
      .id(WorkspaceSetting.browserProfile)
      EditorCard(title: "Hotkey", symbol: "keyboard") {
        HotkeyRecorder(
          owner: .workspace(workspace.id), name: workspace.name, hotkey: workspace.hotkey,
          hub: hub, alignment: .leading
        )
        .focused($focusedSetting, equals: .hotkey)
        Text("Works from any app.")
          .font(.subheadline)
          .foregroundStyle(.secondaryText)
      }
      .id(WorkspaceSetting.hotkey)
      SwitchBehaviorCard(
        switchBehavior: $workspace.switchBehavior, hub: hub, focusedSetting: $focusedSetting
      )
      .id(WorkspaceSetting.switchBehavior)
      WindowLayoutCard(workspace: workspace, hub: hub, focusedSetting: $focusedSetting)
        .id(WorkspaceSetting.windowLayout)
    }
  }

  private var problems: [(setting: WorkspaceSetting, message: String)] {
    Self.problems(
      workspace,
      profileProblem: BrowserProfileCard.savedProblem(
        of: workspace.browserProfile, browsers: browsers, isInstalled: \.isInstalled)?.message,
      isHotkeyTaken: hub.hotkeys.taken.contains(.workspace(workspace.id)),
      default: hub.settings.switchBehavior, isAccessibilityGranted: hub.isAccessibilityGranted,
      failures: hub.openFailures)
  }

  private func show(_ setting: WorkspaceSetting) {
    isExpanded = true
    // A turn later: the cards aren't laid out in the update that adds them, so neither the scroll
    // nor the focus would find one.
    Task {
      scrollTo(setting)
      // With Keyboard navigation off, buttons and pickers refuse the focus, and SwiftUI gives it to
      // the first text field instead: the workspace name, selected, where the next key replaces it.
      if NSApp.isFullKeyboardAccessEnabled { focusedSetting = setting }
    }
  }

  /// "Keep Others Open · Layout saved": the behavior in effect, `default` when the workspace has no
  /// choice of its own, then whether any app has a saved position.
  nonisolated static func summary(_ workspace: Workspace, default: SwitchBehavior) -> String {
    let behavior = workspace.switchBehavior ?? `default`
    return "\(behavior.title) · \(hasSavedLayout(workspace) ? "Layout saved" : "No saved layout")"
  }

  /// What shows under the collapsed header, at most one line per card, in the cards' order.
  /// `profileProblem` is the Browser Profile card's warning about the saved profile.
  nonisolated static func problems(
    _ workspace: Workspace, profileProblem: String?, isHotkeyTaken: Bool, default: SwitchBehavior,
    isAccessibilityGranted: Bool, failures: [Item.ID: String]
  ) -> [(setting: WorkspaceSetting, message: String)] {
    var problems: [(setting: WorkspaceSetting, message: String)] = []
    if let profileProblem {
      problems.append((.browserProfile, profileProblem))
    } else if isProfileMissing(workspace, failures: failures) {
      problems.append((.browserProfile, BrowserProfileCard.missingMessage))
    }
    if isHotkeyTaken, let hotkey = workspace.hotkey {
      problems.append((.hotkey, "Hotkey \(hotkey) is taken by another app."))
    }
    if !isAccessibilityGranted {
      if (workspace.switchBehavior ?? `default`) != .keep {
        problems.append((.switchBehavior, SwitchAccessibilityNote.message))
      }
      if hasSavedLayout(workspace) || workspace.groups.contains(where: { $0.display != nil }) {
        problems.append((.windowLayout, WindowLayoutCard.accessibilityMessage))
      }
    }
    return problems
  }

  /// The last open left tabs out because the workspace has no browser profile. A tab can also carry
  /// a failure from a profile the person has since set to None, which isn't this.
  nonisolated static func isProfileMissing(
    _ workspace: Workspace, failures: [Item.ID: String]
  ) -> Bool {
    workspace.browserProfile == nil
      && workspace.tabs.contains {
        $0.item.isEnabled && failures[$0.item.id] == LaunchPlan.missingProfileMessage
      }
  }

  private nonisolated static func hasSavedLayout(_ workspace: Workspace) -> Bool {
    workspace.apps.contains { $0.app.frame != nil }
  }
}
