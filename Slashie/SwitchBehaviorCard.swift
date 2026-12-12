import SwiftUI

/// The inspector's card for what opening this workspace does to the others.
struct SwitchBehaviorCard: View {
  @Binding var switchBehavior: SwitchBehavior?
  let hub: Hub

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("When Opening This Workspace").font(.titleMd).foregroundStyle(Color(.neutralText))
      // Tags typed as the optional selection, or the picker shows no choice as selected.
      Picker("When Opening This Workspace", selection: $switchBehavior) {
        Text("Default (\(defaultName))").tag(SwitchBehavior?.none)
        Divider()
        ForEach(SwitchBehavior.allCases, id: \.self) {
          Text($0.title).tag(SwitchBehavior?.some($0))
        }
      }
      .labelsHidden()
      // A pop-up is as wide as its widest choice; it keeps to the leading edge, under the title.
      .frame(maxWidth: .infinity, alignment: .leading)
      if (switchBehavior ?? hub.settings.switchBehavior) != .keep, !hub.isAccessibilityGranted {
        SwitchAccessibilityNote()
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(12)
    .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
  }

  // Short, so "Default (…)" fits the 288 pt inspector with every default.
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
  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label(
        "Hiding and closing browser windows need Accessibility.",
        systemImage: "exclamationmark.triangle"
      )
      .font(.bodySm)
      .foregroundStyle(Color(.warning))
      .fixedSize(horizontal: false, vertical: true)
      Button("Open System Settings") { PermissionHelper.open(.accessibility) }
        .buttonStyle(SecondaryButtonStyle())
    }
  }
}
