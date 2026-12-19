import SwiftUI

extension View {
  /// Runs `action` each time the person switches back to Slashie, not when the view appears.
  func onActivation(perform action: @escaping () -> Void) -> some View {
    onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in action() }
  }
}
