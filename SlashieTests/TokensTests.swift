import AppKit
import Testing

@testable import Slashie

@MainActor struct TokensTests {
  let styles: [(StatusLabelStyle, NSColor)] = [
    (.active, .systemGreen), (.warning, .systemOrange), (.error, .systemRed),
  ]

  @Test func `status text meets 4.5 to 1 on the white window in light`() throws {
    for (style, _) in styles {
      let text = try #require(resolved(style.textColor, in: .aqua))
      #expect(contrast(text, on: .white) >= 4.5)
    }
  }

  @Test(arguments: [
    (NSAppearance.Name.aqua, 1.0), (.darkAqua, 30.0 / 255),
  ])
  func `secondary text meets 4.5 to 1 on the window, a card and a selected tile`(
    name: NSAppearance.Name, windowGray: CGFloat
  ) throws {
    let window = NSColor(srgbRed: windowGray, green: windowGray, blue: windowGray, alpha: 1)
    let text = try #require(resolved(NSColor(.secondaryText), in: name))
    let card = try #require(resolved(NSColor(resource: .card), in: name))
    let selected = try #require(resolved(NSColor(resource: .cardSelected), in: name))
    for background in [window, composite(card, over: window), composite(selected, over: window)] {
      #expect(contrast(composite(text, over: background), on: background) >= 4.5)
    }
  }

  @Test func `status text keeps the system colour in dark`() throws {
    for (style, system) in styles {
      let text = try #require(resolved(style.textColor, in: .darkAqua))
      #expect(text == resolved(system, in: .darkAqua))
    }
  }

  @Test func `status text resolves off the main thread`() async {
    let color = StatusLabelStyle.warning.textColor
    let text = await Task.detached { resolved(color, in: .aqua) }.value
    #expect(text == resolved(color, in: .aqua))
  }

  nonisolated private func resolved(_ color: NSColor, in name: NSAppearance.Name) -> NSColor? {
    var result: NSColor?
    NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
      result = color.usingColorSpace(.sRGB)
    }
    return result
  }

  private func composite(_ color: NSColor, over background: NSColor) -> NSColor {
    background.blended(withFraction: color.alphaComponent, of: color.withAlphaComponent(1))!
  }

  private func contrast(_ text: NSColor, on background: NSColor) -> Double {
    let (a, b) = (luminance(text), luminance(background))
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)
  }

  private func luminance(_ color: NSColor) -> Double {
    // `.white` is in a grey colour space, where reading a red component throws.
    let color = color.usingColorSpace(.sRGB)!
    let linear = [color.redComponent, color.greenComponent, color.blueComponent].map {
      $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
  }
}
