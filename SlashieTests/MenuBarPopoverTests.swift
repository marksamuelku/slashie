import AppKit
import Testing

@testable import Slashie

struct MenuBarPopoverTests {
  @Test(arguments: [
    ("Twenty characters!!!", "Twenty characters!!!"),
    ("Twenty-one characters", "Twenty-one…haracters"),
    ("👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻 Client work", "👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻…ient work"),
  ])
  func `a name past 20 characters is shortened in the middle`(name: String, title: String) {
    #expect(MenuBarLabel.title(name) == title)
  }

  @Test(arguments: [
    (true, false, false, nil),
    (true, true, false, NSColor.tertiarySystemFill),
    (true, true, true, .systemFill),
    (true, false, true, .systemFill),
    (false, true, false, nil),
    (false, true, true, nil),
  ])
  func `a tile that can open is highlighted on hover and more while pressed`(
    canOpen: Bool, isHovered: Bool, isPressed: Bool, highlight: NSColor?
  ) {
    #expect(
      WorkspaceTileStyle.highlight(canOpen: canOpen, isHovered: isHovered, isPressed: isPressed)
        == highlight)
  }
}
