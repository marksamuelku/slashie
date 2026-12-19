import Foundation
import Testing

@testable import Slashie

@MainActor struct WindowLayoutCardTests {
  @Test(arguments: [
    (0, 4, "Places each app’s front window where it was saved."),
    (1, 1, "1 of 1 app has a saved position"),
    (1, 4, "1 of 4 apps has a saved position"),
    (3, 4, "3 of 4 apps have a saved position"),
  ])
  func `the status line counts the apps with a saved position`(
    saved: Int, apps: Int, expected: String
  ) {
    #expect(WindowLayoutCard.status(saved: saved, apps: apps) == expected)
  }

  @Test(arguments: [
    (3, [], 0, "Saved 3 apps."),
    (1, [], 0, "Saved 1 app."),
    (3, [], 1, "Saved 3 apps. 1 wasn’t running."),
    (0, [], 2, "Saved 0 apps. 2 weren’t running."),
    (
      2, [Hub.SkippedApp(name: "Safari", reason: .fullScreen)], 0,
      "Saved 2 apps. Skipped Safari (full screen)."
    ),
    (
      1,
      [
        Hub.SkippedApp(name: "Safari", reason: .fullScreen),
        Hub.SkippedApp(name: "Notes", reason: .minimized),
      ], 1, "Saved 1 app. 1 wasn’t running. Skipped Safari (full screen), Notes (minimized)."
    ),
  ])
  func `after a save the status line says what was saved, skipped and not running`(
    saved: Int, skipped: [Hub.SkippedApp], notRunning: Int, expected: String
  ) {
    let save = Hub.LayoutSave(
      workspace: UUID(), saved: saved, skipped: skipped, notRunning: notRunning)
    #expect(WindowLayoutCard.savedMessage(save) == expected)
  }
}
