import AppIntents
import Sparkle
import SwiftUI

@main
struct SlashieApp: App {
  @State private var hub: Hub
  @FocusedValue(\.isHubWindow) private var isHubWindow
  @Environment(\.openWindow) private var openWindow
  @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
  /// Decided once at launch: the welcome window opens in place of the hub.
  private let showsOnboarding: Bool
  private let showsWhatsNew: Bool
  @State private var onboardingStarts = 0

  init() {
    let store = WorkspaceStore()
    let settings = AppSettings(workspaces: store.workspaces)
    showsOnboarding = Onboarding.shows(
      completed: settings.onboardingCompleted, workspaces: store.workspaces,
      storeProblem: store.problem,
      isTestRun: ProcessInfo.processInfo.environment["XCTestBundlePath"] != nil)
    // A hub restored from the last quit opens in place of onboarding: restoration wins over both
    // scenes' launch behaviors, and the hub's restorationBehavior doesn't stop it. Registered,
    // never saved, so it holds for this launch only.
    if showsOnboarding {
      UserDefaults.standard.register(defaults: ["ApplePersistenceIgnoreState": true])
    }
    // An unreadable file is kept aside, and a file with workspaces belongs to someone who used
    // Slashie before: either way, a later launch with no workspaces mustn't show onboarding.
    if !settings.onboardingCompleted, store.problem != nil || !store.workspaces.isEmpty {
      settings.onboardingCompleted = true
    }
    // After the fix-up above: someone upgrading with workspaces but no onboarding flag isn't a
    // fresh install.
    let launch = WhatsNew.launch(
      version: WhatsNew.version, lastSeen: settings.lastSeenVersion,
      onboardingCompleted: settings.onboardingCompleted, hasNotes: !WhatsNew.bundled.isEmpty)
    showsWhatsNew = launch == .show
    if launch == .record { settings.lastSeenVersion = WhatsNew.version }
    let hub = Hub(store: store, settings: settings)
    _hub = State(initialValue: hub)
    // Before launch finishes: an intent run from Shortcuts can launch the app and arrive at once.
    AppDependencyManager.shared.add(dependency: hub)
  }

  var body: some Scene {
    Window(AppInfo.name, id: "hub") {
      HubView(hub: hub)
        // Quitting doesn't take focus from the name field, so a typed name would be lost.
        .onReceive(
          NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)
        ) {
          _ in hub.commitName()
        }
        .focusedSceneValue(\.isHubWindow, true)
    }
    .defaultSize(width: 1280, height: 800)
    .defaultLaunchBehavior(showsOnboarding ? .suppressed : .automatic)
    // A link goes to the app delegate, which opens the hub only for a name with no workspace.
    // Without this, SwiftUI also brings the hub up for every link.
    .handlesExternalEvents(matching: [])
    .commands {
      CommandGroup(after: .appInfo) {
        CheckForUpdatesButton(updater: appDelegate.updaterController.updater)
        Button("What's New") { openWindow(id: "whats-new") }
          .disabled(WhatsNew.bundled.isEmpty)
      }
      // Each opens the hub first: with it closed, the sheet would wait unseen and keep both
      // items disabled until the hub came back.
      CommandGroup(replacing: .newItem) {
        Button("New Workspace") {
          openWindow(id: "hub")
          hub.requestNewWorkspace()
        }
        .keyboardShortcut("n")
        .disabled(hub.isPresenting)
        Button("Capture Current Session…") {
          openWindow(id: "hub")
          hub.requestCapture(saveTo: hub.selection)
        }
        .keyboardShortcut("n", modifiers: [.command, .option])
        .disabled(hub.isPresenting)
      }
      CommandGroup(after: .windowArrangement) {
        Button("Quick Switcher", action: hub.toggleQuickSwitcher)
          .keyboardShortcut("k")
          .disabled(isHubWindow != true || hub.isPresenting)
      }
      CommandMenu("Workspace") {
        // Opens the hub too: with it closed, the editor would wait unseen for it to reopen.
        Button("Edit Workspace") {
          guard let id = hub.selection else { return }
          openWindow(id: "hub")
          hub.edit(id)
        }
        .keyboardShortcut("e")
        .disabled(!hub.canEditWorkspace)
        Button("Show All Workspaces", action: hub.showAllWorkspaces)
          .keyboardShortcut("[")
          .disabled(!hub.canShowAllWorkspaces)
        Divider()
        Button("Open Workspace") {
          if let workspace = hub.selectedWorkspace { hub.open(workspace) }
        }
        .keyboardShortcut("o")
        .disabled(
          !hub.canEditSelection
            || hub.selectedWorkspace?.items.contains(where: \.isEnabled) != true)
        Button("Duplicate Workspace") {
          if let workspace = hub.selectedWorkspace { hub.duplicate(workspace) }
        }
        .keyboardShortcut("d")
        .disabled(!hub.canEditSelection)
        // With several groups, the menu adds to the first.
        Button("Add App…") {
          if let group = hub.selectedWorkspace?.groups[0] { hub.addApps(to: group.id) }
        }
        .disabled(!hub.canEditSelection)
        Button("Add Tab…") { hub.addingTabTo = hub.selectedWorkspace?.groups[0].id }
          .disabled(!hub.canEditSelection)
        Button("New Launch Group", action: hub.addGroup)
          .disabled(!hub.canEditSelection)
        if let workspace = hub.selectedWorkspace, workspace.groups.count > 1 {
          Menu("Launch Groups") {
            ForEach(workspace.groups) { group in
              Menu(group.name) {
                Button("Launch Group") { hub.open(workspace, group: group.id) }
                  .disabled(!group.items.contains(where: \.isEnabled))
                GroupCommands(group: group, workspace: workspace, hub: hub)
              }
            }
          }
          .disabled(!hub.canEditSelection)
        }
        Button("Save Window Layout") {
          if let workspace = hub.selectedWorkspace { hub.saveWindowLayout(of: workspace) }
        }
        .disabled(
          !hub.canEditSelection || !hub.isAccessibilityGranted
            || hub.selection.map(hub.savingLayouts.contains) == true)
        Button("Forget Window Layout…") {
          if let workspace = hub.selectedWorkspace { hub.requestLayoutForget(of: workspace) }
        }
        .disabled(
          !hub.canEditSelection
            || hub.selectedWorkspace?.apps.contains(where: { $0.app.frame != nil }) != true)
        // No ⌘⌫: it would take the shortcut away from text fields, where it deletes a line.
        Button("Delete Workspace…") {
          if let workspace = hub.selectedWorkspace { hub.requestDeletion(of: workspace) }
        }
        .disabled(!hub.canEditSelection)
      }
      CommandGroup(after: .help) {
        Button("Welcome to Slashie") {
          onboardingStarts += 1
          openWindow(id: "onboarding")
        }
      }
    }
    // On a scene, not in a window's view: it runs at every launch, with every window closed too.
    .onChange(of: MenuBarLabel.title(hub: hub), initial: true) { _, title in
      appDelegate.menuBarItem?.title = title
    }
    .onChange(of: hub.settings.showsInDock) { appDelegate.dockIcon?.apply() }
    // The phrase "Open <workspace> in Slashie" is registered per name.
    .onChange(of: hub.store.workspaces.map(\.name), initial: true) {
      SlashieShortcuts.updateAppShortcutParameters()
    }
    // Runs once: only the scenes can hand the delegate `openWindow`.
    .onChange(of: 0, initial: true) { appDelegate.finishLaunch = finishLaunch }
    Window("Welcome to Slashie", id: "onboarding") {
      OnboardingView(hub: hub, starts: onboardingStarts)
    }
    .windowStyle(.hiddenTitleBar)
    .windowResizability(.contentSize)
    .defaultLaunchBehavior(showsOnboarding ? .presented : .suppressed)
    // Restored, a window reopened from Help would show again at a launch the rule says it shouldn't.
    .restorationBehavior(.disabled)
    .handlesExternalEvents(matching: [])
    Window("What's New in Slashie", id: "whats-new") {
      WhatsNewView(settings: hub.settings)
    }
    .windowResizability(.contentSize)
    // Restored, it would show again at the next launch.
    .restorationBehavior(.disabled)
    .handlesExternalEvents(matching: [])
    Settings {
      SettingsView(hub: hub, updater: appDelegate.updaterController.updater)
    }
  }

  private func finishLaunch() {
    // No earlier: macOS has activated a Slashie the person opened only by now.
    appDelegate.dockIcon = DockIcon(settings: hub.settings)
    let item = MenuBarItem(hub: hub, updater: appDelegate.updaterController.updater)
    item.title = MenuBarLabel.title(hub: hub)
    appDelegate.menuBarItem = item
    if showsWhatsNew { openWindow(id: "whats-new") }
    appDelegate.openLink = { url in
      hub.openLink(url) {
        openWindow(id: "hub")
        NSApp.bringForward()
      }
    }
    // SwiftUI opens no launch window for a link that launches Slashie. After the link, so
    // Welcome is in front of a hub the link brought up.
    if showsOnboarding { openWindow(id: "onboarding") }
  }
}

@MainActor private final class AppDelegate: NSObject, NSApplicationDelegate {
  private(set) lazy var updaterController = SPUStandardUpdaterController(
    startingUpdater: false, updaterDelegate: nil, userDriverDelegate: self)
  var menuBarItem: MenuBarItem?
  var dockIcon: DockIcon?
  /// Runs once both it is set and launch has finished: SwiftUI documents no order for the two.
  var finishLaunch: (() -> Void)? {
    didSet { if hasFinishedLaunching { finishLaunch?() } }
  }
  private var hasFinishedLaunching = false
  /// Set as the launch finishes. A link that launches Slashie arrives before that, and waits.
  var openLink: ((URL) -> Void)? {
    didSet {
      for url in waitingLinks { openLink?(url) }
      waitingLinks = []
    }
  }
  private var waitingLinks: [URL] = []

  // Here, not in a view's onOpenURL: SwiftUI handed a link to neither the menu bar label nor a
  // closed hub.
  func application(_ application: NSApplication, open urls: [URL]) {
    guard let openLink else {
      waitingLinks += urls
      return
    }
    for url in urls { openLink(url) }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
    if let dockIcon,
      DockIcon.takesFrontWhenReopened(showsInDock: dockIcon.settings.showsInDock)
    {
      sender.bringForward()
    }
    return true
  }

  // SwiftUI quits an app whose main scene is a single window when that window closes.
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

  // Started any earlier, Sparkle's "check automatically?" prompt opens before the launch window
  // and SwiftUI then opens neither the hub nor onboarding. A test run hosts the tests in the app:
  // it never checks for updates or asks to.
  func applicationDidFinishLaunching(_ notification: Notification) {
    hasFinishedLaunching = true
    finishLaunch?()
    if ProcessInfo.processInfo.environment["XCTestBundlePath"] == nil {
      updaterController.startUpdater()
    }
  }
}

extension AppDelegate: @MainActor SPUStandardUserDriverDelegate {
  var supportsGentleScheduledUpdateReminders: Bool { true }

  func standardUserDriverWillHandleShowingUpdate(
    _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
  ) {
    guard
      DockIcon.focusesUpdate(
        userInitiated: state.userInitiated, policy: NSApp.activationPolicy())
    else { return }
    // On the next turn: Sparkle shows the window after this returns.
    DispatchQueue.main.async { self.updaterController.userDriver.showUpdateInFocus() }
  }
}

struct CheckForUpdatesButton: View {
  let updater: SPUUpdater
  @State private var canCheckForUpdates = false

  var body: some View {
    Button("Check for Updates…") {
      // From the menu bar item, Slashie can be behind another app, and so would Sparkle's windows.
      NSApp.bringForward()
      updater.checkForUpdates()
    }
    .disabled(!canCheckForUpdates)
    .onReceive(updater.publisher(for: \.canCheckForUpdates)) { canCheckForUpdates = $0 }
  }
}

extension FocusedValues {
  /// Set while the hub window is key: ⌘K opens the quick switcher only from there.
  @Entry var isHubWindow: Bool?
}

enum AppInfo {
  static let name = "Slashie"
}
