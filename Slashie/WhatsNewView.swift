import SwiftUI

/// The What's New in Slashie window: this release's notes, opened once after an update and from
/// the app menu.
struct WhatsNewView: View {
  let settings: AppSettings

  @State private var notesHeight: CGFloat = 0
  @Environment(\.dismissWindow) private var dismissWindow

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("What's new in Slashie \(WhatsNew.version)").font(.title2).bold()
      // Sized to the notes up to 600 pt, then it scrolls.
      ScrollView {
        notes.onGeometryChange(for: CGFloat.self, of: \.size.height) { notesHeight = $0 }
      }
      .scrollBounceBehavior(.basedOnSize)
      .frame(height: min(notesHeight, 600))
      HStack {
        Spacer()
        Button("Continue") { dismissWindow() }
          .buttonStyle(.borderedProminent)
          .keyboardShortcut(.defaultAction)
          // Escape: an exit command needs focus inside the window, and nothing here takes it.
          .background {
            Button("Close") { dismissWindow() }
              .keyboardShortcut(.cancelAction)
              .hidden()
          }
      }
    }
    .padding(20)
    .frame(width: 520)
    // Recorded when the window opens: a launch that never showed it shows it at the next one.
    .onAppear { settings.lastSeenVersion = WhatsNew.version }
  }

  private var notes: some View {
    VStack(alignment: .leading, spacing: 8) {
      ForEach(Array(WhatsNew.bundled.enumerated()), id: \.offset) { index, block in
        switch block {
        case .heading(let text):
          Text(text).font(.title3).fontWeight(.semibold)
            .padding(.top, index > 0 ? 8 : 0)
        case .bullet(let text):
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(verbatim: "•")
            Text(text)
          }
        case .paragraph(let text):
          Text(verbatim: text)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .fixedSize(horizontal: false, vertical: true)
  }
}
