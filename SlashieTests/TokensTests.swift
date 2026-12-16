import AppKit
import Testing

@testable import Slashie

struct TokensTests {
  static let styles: [(StatusLabelStyle, NSColor)] = [
    (.active, .systemGreen), (.warning, .systemOrange), (.error, .systemRed),
  ]

  @Test(arguments: styles)
  func `status text meets 4.5 to 1 on the white window in light`(
    style: StatusLabelStyle, system: NSColor
  ) throws {
    let text = try #require(resolved(style.textColor, in: .aqua))
    #expect(contrastOnWhite(text) >= 4.5)
  }

  @Test(arguments: styles)
  func `status text keeps the system colour in dark`(style: StatusLabelStyle, system: NSColor)
    throws
  {
    let text = try #require(resolved(style.textColor, in: .darkAqua))
    #expect(text == resolved(system, in: .darkAqua))
  }

  private func resolved(_ color: NSColor, in name: NSAppearance.Name) -> NSColor? {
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
