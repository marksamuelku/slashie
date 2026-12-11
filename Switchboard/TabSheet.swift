import SwiftUI

struct TabSheet: View {
  let add: (TabItem) -> Void

  @State private var title = ""
  @State private var urlText = ""
  @State private var urlIsInvalid = false
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Add Tab").font(.headlineMd)
      Form {
        TextField("Title", text: $title, prompt: Text("Optional; the site’s address if empty"))
        VStack(alignment: .leading, spacing: 4) {
          TextField("URL", text: $urlText, prompt: Text("example.com/board"))
            .onChange(of: urlText) { urlIsInvalid = false }
          if urlIsInvalid {
            Label(
              "Enter a web address, like example.com/board.", systemImage: "exclamationmark.circle"
            )
            .font(.bodySm)
            .foregroundStyle(Color(.error))
          }
        }
      }
      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button("Add Tab", action: submit)
          .buttonStyle(PrimaryButtonStyle())
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(24)
    .frame(width: 440)
    .background(Color(.neutralBg))
  }

  private func submit() {
    guard let url = TabItem.validatedURL(urlText) else {
      urlIsInvalid = true
      return
    }
    let trimmed = title.trimmingCharacters(in: .whitespaces)
    add(TabItem(title: trimmed.isEmpty ? url.displayName : trimmed, url: url))
    dismiss()
  }
}
