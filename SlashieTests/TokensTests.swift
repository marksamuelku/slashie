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
      #expect(contrastOnWhite(text) >= 4.5)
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

  private func contrastOnWhite(_ color: NSColor) -> Double {
    let linear = [color.redComponent, color.greenComponent, color.blueComponent].map {
      $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4)
    }
    let luminance = 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    return 1.05 / (luminance + 0.05)
  }
}
