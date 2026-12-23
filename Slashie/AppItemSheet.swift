import SwiftUI

/// Edits what one app opens with and its note, on a draft applied by Done.
struct AppItemSheet: View {
  let save: (AppItem) -> Void

  @State private var app: AppItem
  @State private var urlText = ""
  @State private var addProblem: AddProblem?
  // Counts adds of something already listed: a repeat add leaves addProblem unchanged, so this is
  // what scrolls its row back into view.
  @State private var listedAdds = 0
  @FocusState private var isNoteFocused: Bool
  @Environment(\.dismiss) private var dismiss

  private var urlIsBlank: Bool { urlText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

  init(app: AppItem, save: @escaping (AppItem) -> Void) {
    self.save = save
    _app = State(initialValue: app)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      HStack(spacing: 12) {
        AppIcon(url: app.url, size: 40)
        Text(app.name).font(.title2.bold())
      }

      ScrollViewReader { proxy in
        VStack(alignment: .leading, spacing: 8) {
          Text("Opens With").font(.headline)
          if app.opens.isEmpty {
            Text("Nothing yet: the app opens on its own.")
              .font(.callout)
              .foregroundStyle(.secondaryText)
          } else {
            // Scrolls past about six rows, so a long list can't push Done off the screen.
            ScrollView {
              VStack(alignment: .leading, spacing: 0) {
                ForEach(app.opens, id: \.self) { url in
                  let isSelected = addProblem == .alreadyListed(url)
                  HStack(spacing: 8) {
                    if url.isFileURL {
                      AppIcon(url: url, size: 16)
                    } else {
                      Image(systemName: "link").frame(width: 16)
                    }
                    Text(url.displayName).lineLimit(1).truncationMode(.middle)
                      .accessibilityAddTraits(isSelected ? .isSelected : [])
                    Spacer()
                    Button {
                      app.opens.removeAll { $0 == url }
                    } label: {
                      Label("Remove \(url.displayName)", systemImage: "trash")
                        .labelStyle(.iconOnly)
                        .frame(width: 32, height: 32)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.borderless)
                    .help("Remove")
                  }
                  .font(.callout)
                  .padding(4)
                  .background(
                    isSelected ? Color(.card) : .clear, in: .rect(cornerRadius: 6)
                  )
                  .overlay(
                    RoundedRectangle(cornerRadius: 6)
                      .strokeBorder(isSelected ? Color(.cardBorder) : .clear)
                  )
                }
              }
            }
            .frame(maxHeight: 240)
            .fixedSize(horizontal: false, vertical: true)
          }
          HStack {
            Button("Add Files or Folders…") { addFiles() }
            URLField(
              text: $urlText, placeholder: String(localized: "Or a URL, like example.com/board")
            ) {
              urlIsBlank ? done() : addURL()
            }
            .noPeriodOnDoubleSpace()
            .onChange(of: urlText) { addProblem = nil }
            Button("Add URL", action: addURL).disabled(urlIsBlank)
          }
          if addProblem == .invalidURL {
            Label(
              "Enter a web address, like example.com/board.", systemImage: "exclamationmark.circle"
            )
            .font(.callout)
            .labelStyle(.error)
          }
        }
        // On the section, not the list: the list doesn't exist yet when the first adds create it.
        .onChange(of: app.opens) { old, new in
          if new.count > old.count, let added = new.last { proxy.scrollTo(added) }
        }
        .onChange(of: listedAdds) {
          if case .alreadyListed(let url) = addProblem { proxy.scrollTo(url) }
        }
      }

      VStack(alignment: .leading, spacing: 8) {
        Text("Note").font(.headline)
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
          .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 6))
          .overlay {
            RoundedRectangle(cornerRadius: 6)
              .strokeBorder(isNoteFocused ? Color.accentColor : Color(nsColor: .separatorColor))
          }
          .accessibilityLabel("Note")
      }

      HStack {
        Spacer()
        Button("Cancel", role: .cancel) { dismiss() }
          .keyboardShortcut(.cancelAction)
        Button("Done", action: done)
          .buttonStyle(.borderedProminent)
          .keyboardShortcut(.defaultAction)
      }
    }
    .padding(24)
    .frame(width: 520)
  }

  private func done() {
    if !urlIsBlank {
      addURL()
      if addProblem == .invalidURL { return }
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
    if let listed = app.addFiles(panel.urls) {
      addProblem = .alreadyListed(listed)
      listedAdds += 1
    } else {
      addProblem = nil
    }
  }

  private func addURL() {
    guard let url = TabItem.validatedURL(urlText) else {
      addProblem = .invalidURL
      return
    }
    if let listed = app.addWebURL(url) {
      addProblem = .alreadyListed(listed)
      listedAdds += 1
    } else {
      urlText = ""
    }
  }

  /// Why the last add added nothing. A typed URL stays in the field until it changes.
  private enum AddProblem: Equatable {
    case invalidURL
    case alreadyListed(URL)
  }
}
