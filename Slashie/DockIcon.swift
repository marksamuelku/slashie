import AppKit

/// Keeps Slashie in or out of the Dock, as its setting says, and its windows in front while macOS
/// makes the change.
@MainActor final class DockIcon {
  /// Reset as a workspace opens: from then on the front belongs to the workspace's apps.
  static var lastBroughtForward = Date.distantPast

  private let settings: AppSettings
  // Kept: an observed instance that goes away crashes AppKit at the next policy change.
  private let app = NSRunningApplication.current
  private var lastChange = Date.distantPast
  private var policyObservation: NSKeyValueObservation?

  init(settings: AppSettings) {
    self.settings = settings
    NotificationCenter.default.addObserver(
      forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated {
        guard let self,
          Self.returnsToFront(
            at: .now, changed: self.lastChange, broughtForward: Self.lastBroughtForward)
        else { return }
        NSApp.activate(ignoringOtherApps: true)
      }
    }
    // Opening Slashie again, from Finder or with a link, makes macOS put it back in the Dock.
    // Not to the front here: a link's workspace brings its own apps forward.
    policyObservation = app.observe(\.activationPolicy) {
      [weak self] _, _ in
      DispatchQueue.main.async { self?.apply(staysInFront: false) }
    }
    apply()
  }

  func apply(staysInFront: Bool = true) {
    let policy: NSApplication.ActivationPolicy = settings.showsInDock ? .regular : .accessory
    guard NSApp.activationPolicy() != policy else { return }
    // Opened at login or behind other apps, Slashie isn't active and stays behind.
    let wasActive = NSApp.isActive
    lastChange = .now
    NSApp.setActivationPolicy(policy)
    guard staysInFront, wasActive else { return }
    guard policy == .regular else { return NSApp.bringForward() }
    // Activating Slashie alone leaves the menu bar empty: it was already the active app. The Dock
    // has no windows, so nothing shows in between.
    NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?
      .activate()
    DispatchQueue.main.async { NSApp.bringForward() }
  }

  /// Whether Slashie, deactivated at `now`, comes back to the front. macOS deactivates it up to a
  /// moment after its Dock icon changes, even once it is in front again. Later, or when nothing
  /// asked for the front, it is the person or another app taking over.
  nonisolated static func returnsToFront(
    at now: Date, changed: Date, broughtForward: Date
  ) -> Bool {
    now.timeIntervalSince(changed) < 0.5 && now.timeIntervalSince(broughtForward) < 0.5
  }
}

extension NSApplication {
  /// Brings Slashie in front of the app the person is in. macOS refuses the cooperative
  /// `activate()` at times, even right after a click on the menu bar item, and without a Dock icon
  /// a window left behind is hard to get back to.
  func bringForward() {
    DockIcon.lastBroughtForward = .now
    activate(ignoringOtherApps: true)
  }
}
