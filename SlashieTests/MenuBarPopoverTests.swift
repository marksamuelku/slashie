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
}
