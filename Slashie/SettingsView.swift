import ServiceManagement
import Sparkle
import SwiftUI

enum SettingsTab {
  case general, browsers, shortcuts
}

struct SettingsView: View {
  @Bindable var hub: Hub
  let updater: SPUUpdater
  // Held above the tabs: a tab switch rebuilds GeneralSettings and would lose a pending approval.
  @State private var launchAtLogin = LaunchAtLogin.off
  @State private var launchAtLoginError: String?

  var body: some View {
    TabView(selection: $hub.settingsTab) {
      Tab("General", systemImage: "gearshape", value: .general) {
        GeneralSettings(
          settings: hub.settings, isAccessibilityGranted: hub.isAccessibilityGranted,
          updater: updater, launchAtLogin: $launchAtLogin, launchAtLoginError: $launchAtLoginError
        )
        .modifier(FitsRows())
      }
      Tab("Browsers", systemImage: "globe", value: .browsers) {
        BrowserSettings(workspaces: hub.store.workspaces).modifier(FitsRows())
      }
      Tab("Shortcuts", systemImage: "keyboard", value: .shortcuts) {
        ShortcutsSettings(hub: hub).modifier(FitsRows())
      }
    }
    .formStyle(.grouped)
    .toggleStyle(.switch)
    .frame(width: 720)
    // Read on every activation, whichever tab is on screen: a pending approval ends only when a
    // read sees another status, so a change made in Login Items while another tab showed would
    // otherwise leave General waiting. Coming back from System Settings › General › Login Items
    // also drops an error the change made there may have fixed.
    .onActivation {
      launchAtLogin = LaunchAtLogin(
        SMAppService.mainApp.status, after: launchAtLogin, turningOn: false)
      launchAtLoginError = nil
    }
  }

  nonisolated static func lastCheckedLine(
    _ date: Date?, locale: Locale = .current, timeZone: TimeZone = .current
  ) -> String {
    guard let date else { return "Not checked yet." }
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.timeZone = timeZone
    formatter.dateStyle = .medium
    formatter.timeStyle = .short
    formatter.doesRelativeDateFormatting = true
    // Lowercase "today" after "Checked".
    formatter.formattingContext = .middleOfSentence
    return "Checked \(formatter.string(from: date))."
  }

  nonisolated static func usedByLine(_ workspaces: [String]) -> String {
    workspaces.isEmpty ? "Not used" : "Used by \(workspaces.joined(separator: ", "))"
  }
}

/// The Settings window takes its height from the tab, but a form scrolls and has no height of its
/// own: this makes it as tall as its rows, up to a cap past which it scrolls.
private struct FitsRows: ViewModifier {
  @State private var height: CGFloat?

  func body(content: Content) -> some View {
    content
      .onScrollGeometryChange(for: CGFloat.self) {
        $0.contentSize.height
      } action: {
        height = $1
      }
      // Fits a 13-inch screen with the toolbar and the menu bar.
      .frame(height: height.map { min($0, 640) })
      // A form that fits would still show its scroller.
      .scrollDisabled(height.map { $0 <= 640 } ?? false)
  }
}

private struct GeneralSettings: View {
  @Bindable var settings: AppSettings
  let isAccessibilityGranted: Bool
  let updater: SPUUpdater
  // Read from the system each time, never stored: the person can also change it in Login Items.
  @Binding var launchAtLogin: LaunchAtLogin
  @Binding var launchAtLoginError: String?
  // The updater's own setting, observed rather than stored: Sparkle's first-launch prompt sets it
  // too.
  @State private var checksAutomatically = false
  @State private var lastCheck: Date?

  private var launchAtLoginProblem: String? {
    launchAtLoginError
      ?? (launchAtLogin == .awaitingApproval
        ? "Turn Slashie on in System Settings › General › Login Items to launch it at login." : nil)
  }

  var body: some View {
    Form {
      Section("Startup") {
        // A closure, not the method: CI's Swift 6.3.3 crashes in IRGen on the method reference.
        Toggle(isOn: Binding(get: { launchAtLogin != .off }, set: { setLaunchesAtLogin($0) })) {
          Text("Launch Slashie at Login")
          Text("Keeps the menu bar switcher ready.").foregroundStyle(.secondaryText)
        }
        if let launchAtLoginProblem {
          HStack(spacing: 12) {
            Label(launchAtLoginProblem, systemImage: "exclamationmark.triangle")
              .labelStyle(.error)
              .fixedSize(horizontal: false, vertical: true)
            Spacer()
            if launchAtLogin == .awaitingApproval {
              Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
            }
          }
        }
        Toggle(isOn: $settings.showsActiveWorkspaceInMenuBar) {
          Text("Show Active Workspace in Menu Bar")
          Text("Its name sits beside the Slashie icon.").foregroundStyle(.secondaryText)
        }
        Toggle(isOn: $settings.showsInDock) {
          Text("Show Slashie in the Dock")
          Text("When off, Slashie stays in the menu bar.").foregroundStyle(.secondaryText)
        }
      }
      Section("Switching") {
        Picker(selection: $settings.switchBehavior) {
          ForEach(SwitchBehavior.allCases, id: \.self) { Text($0.title).tag($0) }
        } label: {
          Text("When opening a workspace")
          Text("Each workspace can choose its own.").foregroundStyle(.secondaryText)
        }
        if settings.switchBehavior != .keep, !isAccessibilityGranted {
          SwitchAccessibilityNote()
        }
      }
      Section("Updates") {
        Toggle(
          "Check for Updates Automatically",
          isOn: Binding(
            get: { checksAutomatically }, set: { updater.automaticallyChecksForUpdates = $0 }))
        LabeledContent {
          CheckForUpdatesButton(updater: updater)
            .buttonStyle(.bordered)
        } label: {
          Text(
            verbatim:
              "Slashie \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as! String)"
          )
          Text(SettingsView.lastCheckedLine(lastCheck)).foregroundStyle(.secondaryText)
        }
      }
    }
    .onAppear { readLaunchAtLogin(turningOn: false) }
    .onReceive(updater.publisher(for: \.automaticallyChecksForUpdates)) {
      checksAutomatically = $0
    }
    // The last check date isn't observable; a check toggles canCheckForUpdates as it starts and
    // ends.
    .onReceive(updater.publisher(for: \.canCheckForUpdates)) { _ in
      lastCheck = updater.lastUpdateCheckDate
    }
  }

  private func readLaunchAtLogin(turningOn: Bool) {
    launchAtLogin = LaunchAtLogin(
      SMAppService.mainApp.status, after: launchAtLogin, turningOn: turningOn)
    launchAtLoginError = nil
  }

  private func setLaunchesAtLogin(_ isOn: Bool) {
    do {
      if isOn {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      readLaunchAtLogin(turningOn: isOn)
    } catch {
      readLaunchAtLogin(turningOn: isOn)
      // Not approved in Login Items: register() throws, and the hint already says what to do.
      if !isOn || launchAtLogin != .awaitingApproval {
        launchAtLoginError =
          "Couldn’t \(isOn ? "turn on" : "turn off") launch at login: \(error.localizedDescription)"
      }
    }
  }
}

private struct BrowserSettings: View {
  let workspaces: [Workspace]

  @State private var browsers = ChromiumBrowser.detectInstalled()

  var body: some View {
    Form {
      Section {
        ForEach(browsers, id: \.browser) { detected in
          switch detected.profiles {
          case .success(let profiles):
            // Identified by browser and directory: the section flattens every browser's rows
            // into one list, where "Default" alone would repeat one browser's row for another's.
            ForEach(
              profiles.map {
                (BrowserTarget.chromium(detected.browser, profileDirectory: $0.directory), $0)
              },
              id: \.0
            ) { target, profile in
              ProfileRow(
                bundleIdentifier: detected.browser.bundleIdentifier,
                title: [detected.browser.rawValue, profile.name].filter { !$0.isEmpty }
                  .joined(separator: " · "),
                line: SettingsView.usedByLine(workspaces(using: target)))
            }
          case .failure(let error):
            UnreadableRow(browser: detected.browser, failure: LocalStateFailure(error))
          }
        }
        ProfileRow(
          bundleIdentifier: BrowserTarget.safariBundleIdentifier, title: "Safari",
          line: "Default profile · URLs only")
      } header: {
        HStack {
          Text("Browser Profiles")
          Spacer()
          Button("Rescan Browsers", systemImage: "arrow.clockwise") {
            browsers = ChromiumBrowser.detectInstalled()
          }
          .buttonStyle(.bordered)
        }
      } footer: {
        if browsers.isEmpty {
          Text(
            "No Chrome, Brave or Edge profiles found. Install or open one to give workspaces their own browser profile."
          )
          .foregroundStyle(.secondaryText)
        }
      }
    }
    // Coming back from System Settings with Full Disk Access granted shows the profiles with no
    // rescan.
    .onActivation {
      browsers = ChromiumBrowser.detectInstalled()
    }
  }

  private func workspaces(using profile: BrowserTarget) -> [String] {
    workspaces.filter { $0.browserProfile == profile }.map(\.name)
  }
}

private struct ProfileRow: View {
  let bundleIdentifier: String
  let title: String
  let line: String

  var body: some View {
    HStack(spacing: 10) {
      if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
        AppIcon(url: app, size: 24)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(title).lineLimit(1)
        Text(line)
          .font(.subheadline)
          .foregroundStyle(.secondaryText)
          .lineLimit(1)
      }
    }
  }
}

private struct UnreadableRow: View {
  let browser: ChromiumBrowser
  let failure: LocalStateFailure

  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: "exclamationmark.triangle.fill")
        .foregroundStyle(.orange)
        .frame(width: 24, height: 24)
      VStack(alignment: .leading, spacing: 2) {
        Text(browser.rawValue).lineLimit(1)
        Text(failure.note(for: browser))
          .font(.subheadline)
          .foregroundStyle(.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer()
      if failure == .needsFullDiskAccess {
        Button("Open System Settings") {
          PermissionHelper.open(.fullDiskAccess)
        }
      }
    }
  }
}

enum LaunchAtLogin: Equatable {
  case off, on
  /// Turned on here, but not yet allowed in System Settings › General › Login Items.
  case awaitingApproval

  /// The system reports `requiresApproval` both while a turn-on waits for the person and after the
  /// person turned Slashie off in Login Items. Only a turn-on here makes it the first, and it stays
  /// so until the system reports another status.
  init(_ status: SMAppService.Status, after previous: LaunchAtLogin, turningOn: Bool) {
    self =
      switch status {
      case .enabled: .on
      case .requiresApproval where turningOn || previous == .awaitingApproval: .awaitingApproval
      default: .off
      }
  }
}

private struct ShortcutsSettings: View {
  let hub: Hub

  var body: some View {
    Form {
      Section {
        LabeledContent("Open Quick Switcher") {
          HotkeyRecorder(
            owner: .quickSwitcher, name: "Quick Switcher",
            hotkey: hub.settings.quickSwitcherHotkey, hub: hub)
        }
        if hub.store.workspaces.isEmpty {
          Text("No workspaces yet. Each workspace you create gets a hotkey here.")
            .foregroundStyle(.secondaryText)
        }
        ForEach(hub.store.workspaces) { workspace in
          LabeledContent {
            HotkeyRecorder(
              owner: .workspace(workspace.id), name: workspace.name, hotkey: workspace.hotkey,
              hub: hub)
          } label: {
            Label {
              Text(verbatim: "Launch \(workspace.name)").lineLimit(1)
            } icon: {
              Image(systemName: workspace.icon)
                .foregroundStyle(workspace.iconColor?.color ?? .accentColor)
                // Symbols differ in width; a fixed column lines the names up.
                .frame(width: 20)
            }
          }
        }
      } header: {
        Text("Global Hotkeys")
      } footer: {
        Text("Work from any app. Click a shortcut to record a new one.")
          .foregroundStyle(.secondaryText)
      }
    }
  }
}
