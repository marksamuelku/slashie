import SwiftUI

/// The What's New in Slashie window: this release's notes, opened once after an update and from
/// the app menu.
struct WhatsNewView: View {
  let settings: AppSettings

  @State private var position = ScrollPosition(edge: .top)
  @Environment(\.dismissWindow) private var dismissWindow

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("What's new in Slashie \(WhatsNew.version)").font(.title2).bold()
      // Sized in layout, not from a measured height: a window opened at launch is placed
      // before a measurement lands, and then grew past the bottom of the screen.
      UpToHeight(maxHeight: 600) {
        ScrollView { notes }
          .scrollBounceBehavior(.basedOnSize)
          .scrollPosition($position)
      }
      HStack {
        if let allReleases = WhatsNew.allReleases(
          website: Bundle.main.object(forInfoDictionaryKey: "SlashieWebsiteURL") as? String,
          version: WhatsNew.version)
        {
          Link("All Releases", destination: allReleases)
        }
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
    .onAppear {
      settings.lastSeenVersion = WhatsNew.version
      // The window keeps its view when closed, so a reopen would show the old scroll position.
      position.scrollTo(edge: .top)
    }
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
        case .image(let alt, let path):
          NotesImage(alt: alt, path: path)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .fixedSize(horizontal: false, vertical: true)
  }
}

private struct NotesImage: View {
  let alt: String
  let path: String

  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    // The build fails when a file is missing, so this always finds one.
    if let image = Bundle.main.url(
      forResource: colorScheme == .dark ? "\(path)-dark" : path, withExtension: "png"
    ).flatMap(NSImage.init(contentsOf:)) {
      Image(nsImage: image)
        .resizable()
        .scaledToFit()
        .clipShape(.rect(cornerRadius: 14))
        .accessibilityLabel(alt)
    }
  }
}

/// Its content's ideal height up to `maxHeight`; past that the content gets `maxHeight`.
private struct UpToHeight: Layout {
  let maxHeight: CGFloat

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let ideal = subviews[0].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
    return CGSize(width: ideal.width, height: min(ideal.height, maxHeight))
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
  }
}
