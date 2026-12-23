import SwiftUI

struct TabSheet: View {
  let add: (TabItem) -> Void

  @State private var title = ""
  @State private var urlText = ""
  @State private var urlIsInvalid = false
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Add Tab").font(.title2.bold())
      Form {
        TextField("Title", text: $title, prompt: Text("Optional; the site’s address if empty"))
        VStack(alignment: .leading, spacing: 4) {
          LabeledContent("URL") {
            URLField(
              text: $urlText, placeholder: String(localized: "example.com/board"), submit: submit
            )
            .noPeriodOnDoubleSpace()
            .accessibilityLabel("URL")
          }
          // Without it, a labelled view sits closer to the row above than a `TextField` does.
          .frame(minHeight: 24)
          .onChange(of: urlText) { urlIsInvalid = false }
          if urlIsInvalid {
            Label(
              "Enter a web address, like example.com/board.", systemImage: "exclamationmark.circle"
            )
            .font(.callout)
            .labelStyle(.error)
          }
        }
      }
      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button("Add Tab", action: submit)
          .buttonStyle(.borderedProminent)
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(24)
    .frame(width: 440)
  }

  private func submit() {
    guard let url = TabItem.validatedURL(urlText) else {
      urlIsInvalid = true
      return
    }
    add(TabItem(title: TabItem.validatedTitle(title, for: url), url: url))
    dismiss()
  }
}
