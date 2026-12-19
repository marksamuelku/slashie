import SwiftUI

/// The editor's card for what opening this workspace does to the others.
struct SwitchBehaviorCard: View {
  @Binding var switchBehavior: SwitchBehavior?
  let hub: Hub
  var focusedSetting: FocusState<WorkspaceSetting?>.Binding

  var body: some View {
    EditorCard(title: "When Opening This Workspace", symbol: "eye.slash") {
      // Tags typed as the optional selection, or the picker shows no choice as selected.
      Picker("When Opening This Workspace", selection: $switchBehavior) {
        Text("Default (\(defaultName))").tag(SwitchBehavior?.none)
        Divider()
        ForEach(SwitchBehavior.allCases, id: \.self) {
          Text($0.title).tag(SwitchBehavior?.some($0))
        }
      }
      .labelsHidden()
      if (switchBehavior ?? hub.settings.switchBehavior) != .keep, !hub.isAccessibilityGranted {
        SwitchAccessibilityNote()
          .focused(focusedSetting, equals: .switchBehavior)
      }
    }
  }

  // Short, so "Default (…)" fits the narrowest card with every default.
  private var defaultName: String {
    switch hub.settings.switchBehavior {
    case .keep: "Keep Open"
    case .hide: "Hide"
    case .quit: "Quit"
    }
  }
}

/// Shown under a Hide Others or Quit Others choice while Accessibility isn't granted.
struct SwitchAccessibilityNote: View {
  nonisolated static let message = "Hiding and closing browser windows need Accessibility."

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label(Self.message, systemImage: "exclamationmark.triangle")
        .font(.callout)
        .labelStyle(.warning)
        .fixedSize(horizontal: false, vertical: true)
      Button("Open System Settings") { PermissionHelper.open(.accessibility) }
        .buttonStyle(.bordered)
    }
  }
}
