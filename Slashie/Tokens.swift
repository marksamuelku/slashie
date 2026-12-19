import SwiftUI

// DESIGN.md's app-owned tokens. System colours and text styles go by their own names
// (`Color.accentColor`, `.primary`, `.title2`); the app-owned colours are the colour sets in
// Assets.xcassets (`Color(.card)`), and the secondary text and light status-text shades below.
extension Font {
  static let tileTitle = Font.system(size: 20, weight: .semibold)
}

extension ShapeStyle where Self == Color {
  /// Secondary text. The system's secondary label is under 4.5:1 in light appearance, even on white;
  /// `.secondary` stays for symbols and dimmed text.
  static var secondaryText: Color { .primary.opacity(0.75) }
}

/// A status line: Active, a warning or an error. The glyph and dark appearance keep the system
/// colour; in light the text takes a darker shade, because the system green, orange and red are
/// under 4.5:1 on the white window.
struct StatusLabelStyle: LabelStyle {
  let symbolColor: NSColor
  let lightText: NSColor

  // AppKit can resolve the colour off the main thread, where a main-actor closure traps.
  nonisolated var textColor: NSColor {
    NSColor(name: nil) { [symbolColor, lightText] appearance in
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? symbolColor : lightText
    }
  }

  func makeBody(configuration: Configuration) -> some View {
    Label {
      configuration.title.foregroundStyle(Color(nsColor: textColor))
    } icon: {
      configuration.icon.foregroundStyle(Color(nsColor: symbolColor))
    }
  }
}

extension LabelStyle where Self == StatusLabelStyle {
  static var active: Self {
    StatusLabelStyle(symbolColor: .systemGreen, lightText: srgb(0x1A7530))
  }
  static var warning: Self {
    StatusLabelStyle(symbolColor: .systemOrange, lightText: srgb(0xA04E00))
  }
  static var error: Self {
    StatusLabelStyle(symbolColor: .systemRed, lightText: srgb(0xC8001A))
  }

  private static func srgb(_ hex: Int) -> NSColor {
    NSColor(
      srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}
