import SwiftUI

/// Edits what one app opens with and its note, on a draft applied by Done.
struct AppItemSheet: View {
  let save: (AppItem) -> Void

  @State private var app: AppItem
  @State private var urlText = ""
  @State private var urlIsInvalid = false
  @FocusState private var isNoteFocused: Bool
  @Environment(\.dismiss) private var dismiss

  init(app: AppItem, save: @escaping (AppItem) -> Void) {
    self.save = save
    _app = State(initialValue: app)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      HStack(spacing: 12) {
        AppIcon(url: app.url, size: 40)
        Text(app.name).font(.headlineMd)
      }

      ScrollViewReader { proxy in
        VStack(alignment: .leading, spacing: 8) {
          Text("Opens With").font(.titleMd)
          if app.opens.isEmpty {
            Text("Nothing yet: the app opens on its own.")
              .font(.bodySm)
              .foregroundStyle(Color(.onSurfaceVariant))
          } else {
            // Scrolls past about six rows, so a long list can't push Done off the screen.
            ScrollView {
              VStack(alignment: .leading, spacing: 8) {
                ForEach(app.opens, id: \.self) { url in
                  HStack(spacing: 8) {
                    if url.isFileURL {
                      AppIcon(url: url, size: 16)
                    } else {
                      Image(systemName: "link").frame(width: 16)
                    }
                    Text(url.displayName).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Remove \(url.displayName)", systemImage: "trash") {
                      app.opens.removeAll { $0 == url }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(IconButtonStyle())
                    .help("Remove")
                  }
                  .font(.bodySm)
                }
              }
            }
            .frame(maxHeight: 240)
            .fixedSize(horizontal: false, vertical: true)
          }
          HStack {
            Button("Add Files or Folders…") { addFiles() }
            TextField("Or a URL, like example.com/board", text: $urlText)
              .onSubmit { urlText.trimmingCharacters(in: .whitespaces).isEmpty ? done() : addURL() }
              .onChange(of: urlText) { urlIsInvalid = false }
            Button("Add URL", action: addURL).disabled(urlText.isEmpty)
          }
          if urlIsInvalid {
            Label(
              "Enter a web address, like example.com/board.", systemImage: "exclamationmark.circle"
            )
            .font(.bodySm)
            .foregroundStyle(Color(.error))
          }
        }
        // On the section, not the list: the list doesn't exist yet when the first adds create it.
        .onChange(of: app.opens) { old, new in
          if new.count > old.count, let added = new.last { proxy.scrollTo(added) }
        }
      }

      VStack(alignment: .leading, spacing: 8) {
        Text("Note").font(.titleMd)
        // A TextEditor, not a vertical TextField: Return in that field runs Done instead of
        // starting a new line.
        TextEditor(text: $app.note)
          .font(.body)
          .scrollContentBackground(.hidden)
          .focused($isNoteFocused)
          .padding(.vertical, 4)
          // A fixed height: sized to its text, the editor sometimes reported a wrong height on the
          // sheet's first layout, and the URL field took up the difference.
          .frame(height: 72)
          .overlay(alignment: .topLeading) {
            if app.note.isEmpty {
              Text("Channels, accounts, anything to remember")
                .foregroundStyle(Color(nsColor: .placeholderTextColor))
                .padding(.leading, 5)
                .padding(.top, 4)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
          }
          .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
          .overlay {
            RoundedRectangle(cornerRadius: 6)
              .strokeBorder(isNoteFocused ? Color(.accent) : Color(.outlineVariant))
          }
          .accessibilityLabel("Note")
      }

      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button("Done", action: done)
          .buttonStyle(PrimaryButtonStyle())
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(24)
    .frame(width: 520)
    .background(Color(.neutralBg))
  }

  private func done() {
    if !urlText.trimmingCharacters(in: .whitespaces).isEmpty {
      addURL()
      if urlIsInvalid { return }
    }
    save(app)
    dismiss()
  }

  private func addFiles() {
    let panel = NSOpenPanel()
    panel.canChooseDirectories = true
    panel.allowsMultipleSelection = true
    panel.prompt = "Add"
    guard panel.runModal() == .OK else { return }
    app.opens += panel.urls.filter { !app.opens.contains($0) }
  }

  private func addURL() {
    guard let url = TabItem.validatedURL(urlText) else {
      urlIsInvalid = true
      return
    }
    if !app.opens.contains(url) { app.opens.append(url) }
    urlText = ""
  }
}
