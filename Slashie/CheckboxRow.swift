import SwiftUI

/// One app or tab to keep or leave out: a native checkbox whose label is the whole row, so a click
/// anywhere on it counts, once.
struct CheckboxRow<Content: View>: View {
  let name: String
  /// What else the row says, as VoiceOver's hint: in the label it would bury the name.
  let detail: String
  @Binding var isOn: Bool
  let minHeight: CGFloat
  @ViewBuilder let content: Content

  var body: some View {
    Toggle(isOn: $isOn) {
      HStack(spacing: 10) { content }
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
        .contentShape(.rect)
    }
    .toggleStyle(.checkbox)
    .accessibilityLabel(Text(verbatim: name))
    .accessibilityHint(Text(verbatim: detail))
  }
}
