import SwiftUI

// DESIGN.md's app-owned tokens. System colours and text styles go by their own names
// (`Color.accentColor`, `.secondary`, `.title2`); the app-owned colours are the colour sets in
// Assets.xcassets (`Color(.card)`) and the light status-text shades below.
extension Font {
  static let tileTitle = Font.system(size: 20, weight: .semibold)
}

/// A status line: Active, a warning or an error. The glyph and dark appearance keep the system
/// colour; in light the text takes a darker shade, because the system green, orange and red are
/// under 4.5:1 on the white window.
nonisolated struct StatusLabelStyle: LabelStyle {
  let symbolColor: NSColor
  let lightText: NSColor

  var textColor: NSColor {
    NSColor(name: nil) { [symbolColor, lightText] appearance in
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? symbolColor : lightText
    }
  }

  func makeBody(configuration: Configuration) -> some View {
    // The inner style breaks the recursion: a Label in makeBody would take this style again.
    Label {
      configuration.title.foregroundStyle(Color(nsColor: textColor))
    } icon: {
      configuration.icon.foregroundStyle(Color(nsColor: symbolColor))
    }
    .labelStyle(.titleAndIcon)
  }
}

extension LabelStyle where Self == StatusLabelStyle {
  nonisolated static var active: Self {
    StatusLabelStyle(symbolColor: .systemGreen, lightText: srgb(0x1A7530))
  }
  nonisolated static var warning: Self {
    StatusLabelStyle(symbolColor: .systemOrange, lightText: srgb(0xA04E00))
  }
  nonisolated static var error: Self {
    StatusLabelStyle(symbolColor: .systemRed, lightText: srgb(0xC8001A))
  }

  nonisolated private static func srgb(_ hex: Int) -> NSColor {
    NSColor(
      srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}
