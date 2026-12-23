import SwiftUI

/// One app or tab to keep or leave out: a native checkbox whose label is the whole row, so a click
/// anywhere on it counts, once.
struct CheckboxRow<Content: View>: View {
  let name: String
  /// What else the row says, as VoiceOver's hint: in the label it would bury the name.
  let detail: String
  @Binding var isOn: Bool
  let height: CGFloat
  @ViewBuilder let content: Content

  var body: some View {
    Toggle(isOn: $isOn) {
      // The content lies over the label: inside it, the checkbox would line up with the first line
      // of text, which in a row of two lines is above the middle.
      Color.clear
        .frame(height: height)
        .overlay(alignment: .leading) {
          HStack(spacing: 10) { content }
            // A fixed colour, or macOS dims a disabled row's name on top of the row's own dimming.
            .foregroundStyle(Color(nsColor: .labelColor))
        }
        .contentShape(.rect)
    }
    .toggleStyle(.checkbox)
    // The control ignores clicks above and below its checkbox, and between it and the label. A
    // click that also brings the window forward counts, as it does on the control.
    .background {
      Color.clear.contentShape(.rect).onTapGesture { isOn.toggle() }
        .allowsWindowActivationEvents()
    }
    .accessibilityLabel(Text(verbatim: name))
    .accessibilityHint(Text(verbatim: detail))
  }
}
