import ServiceManagement
import SwiftUI

struct SettingsView: View {
  let hub: Hub
  // Held above the tabs: a tab switch rebuilds GeneralSettings and would lose a pending approval.
  @State private var launchAtLogin = LaunchAtLogin.off

  var body: some View {
    TabView {
      Tab("Browser Profiles", systemImage: "globe") {
        BrowserProfilesSettings(workspaces: hub.store.workspaces)
      }
      Tab("General", systemImage: "slider.horizontal.3") {
        GeneralSettings(
          settings: hub.settings, isAccessibilityGranted: hub.isAccessibilityGranted,
          launchAtLogin: $launchAtLogin)
      }
      Tab("Shortcuts", systemImage: "keyboard") {
        ShortcutsSettings(hub: hub)
      }
    }
    .frame(width: 896)
    // Read on every activation, whichever tab is on screen: a pending approval ends only when a
    // read sees another status, so a change made in Login Items while another tab showed would
    // otherwise leave General waiting.
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in
      launchAtLogin = LaunchAtLogin(
        SMAppService.mainApp.status, after: launchAtLogin, turningOn: false)
    }
  }
}

private struct BrowserProfilesSettings: View {
  let workspaces: [Workspace]

  @State private var browsers = ChromiumBrowser.detectInstalled()

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      HStack(spacing: 12) {
        VStack(alignment: .leading, spacing: 4) {
          Text("Browser Profile Mapping")
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(Color(.neutralText))
          Text("Detected browser profiles on your Mac and which workspaces use them.")
            .font(.system(size: 12))
            .foregroundStyle(Color(.onSurfaceVariant))
        }
        Spacer()
        Button {
          browsers = ChromiumBrowser.detectInstalled()
        } label: {
          Label("Rescan Browsers", systemImage: "arrow.clockwise")
            .font(.system(size: 13, weight: .semibold))
        }
      }

      ScrollView {
        VStack(spacing: 0) {
          ForEach(browsers, id: \.browser) { detected in
            switch detected.profiles {
            case .success(let profiles):
              ForEach(profiles, id: \.directory) { profile in
                ProfileRow(
                  symbol: "globe",
                  title: [detected.browser.rawValue, profile.name].filter { !$0.isEmpty }
                    .joined(separator: " · "),
                  detail: [profile.directory, profile.account].compactMap(\.self)
                    .joined(separator: " · "),
                  dimmed: false,
                  usedBy: workspaces(
                    using: .chromium(detected.browser, profileDirectory: profile.directory)))
                Divider().overlay(Color(.outlineVariant))
              }
            case .failure(let error):
              UnreadableRow(browser: detected.browser, failure: LocalStateFailure(error))
              Divider().overlay(Color(.outlineVariant))
            }
          }
          ProfileRow(
            symbol: "safari", title: "Safari", detail: "Default profile · URLs only",
            dimmed: true, usedBy: workspaces(using: .safari))
        }
        .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
        if browsers.isEmpty {
          Text(
            "No Chrome, Brave or Edge profiles found. Install or open one to give workspaces their own browser profile."
          )
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.top, 12)
        }
      }
    }
    .padding(24)
    .frame(minHeight: 600, alignment: .top)
    .background(Color(.neutralBg))
    // Coming back from System Settings with Full Disk Access granted shows the profiles with no
    // rescan.
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in
      browsers = ChromiumBrowser.detectInstalled()
    }
  }

  private func workspaces(using profile: BrowserTarget) -> [String] {
    workspaces.filter { $0.browserProfile == profile }.map(\.name)
  }
}

private struct ProfileRow: View {
  let symbol: String
  let title: String
  let detail: String
  // Safari and the empty state: present, but not a profile a workspace can open tabs in.
  let dimmed: Bool
  let usedBy: [String]

  var body: some View {
    // The pills sit beside the profile while both fit, and drop under its name when they don't.
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 12) {
        icon
        text
        Spacer()
        pills
      }
      HStack(alignment: .top, spacing: 12) {
        icon
        VStack(alignment: .leading, spacing: 8) {
          text
          HStack(spacing: 8) { pills }
        }
        Spacer(minLength: 0)
      }
    }
    .padding(16)
  }

  private var icon: some View {
    Image(systemName: symbol)
      .font(.system(size: 18))
      .foregroundStyle(Color(dimmed ? .onSurfaceVariant : .onSecondaryContainer))
      .frame(width: 40, height: 40)
      .background(
        Color(dimmed ? .surfaceContainer : .secondaryContainer), in: .rect(cornerRadius: 8))
  }

  private var text: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(.system(size: 14, weight: .semibold))
        .foregroundStyle(Color(.neutralText))
        .lineLimit(1)
      Text(detail)
        .font(.bodySm)
        .foregroundStyle(Color(.onSurfaceVariant))
        .lineLimit(1)
    }
  }

  // Two names, then a count: more pills than that shrink until no name can be read.
  @ViewBuilder private var pills: some View {
    ForEach(usedBy.prefix(2), id: \.self) { name in
      pill(name).help(name)
    }
    if usedBy.count > 2 {
      pill("+\(usedBy.count - 2)")
        .help(usedBy.dropFirst(2).joined(separator: ", "))
        .accessibilityLabel(usedBy.dropFirst(2).joined(separator: ", "))
    }
  }

  private func pill(_ text: String) -> some View {
    Text(text)
      .font(.labelLg)
      .foregroundStyle(Color(.neutralText))
      .lineLimit(1)
      .padding(.horizontal, 12)
      .padding(.vertical, 4)
      .background(Color(.surfaceContainer), in: .capsule)
      .overlay(Capsule().strokeBorder(Color(.outlineVariant)))
  }
}

private struct UnreadableRow: View {
  let browser: ChromiumBrowser
  let failure: LocalStateFailure

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: "exclamationmark.triangle.fill")
        .font(.system(size: 18))
        .foregroundStyle(Color(.warning))
        .frame(width: 40, height: 40)
        .background(Color(.surfaceContainer), in: .rect(cornerRadius: 8))
      VStack(alignment: .leading, spacing: 4) {
        Text(browser.rawValue)
          .font(.system(size: 14, weight: .semibold))
          .foregroundStyle(Color(.neutralText))
          .lineLimit(1)
        Group {
          switch failure {
          case .needsFullDiskAccess:
            Text("Slashie needs Full Disk Access to read this browser’s profiles.")
          case .unexpectedFormat:
            Text("Couldn’t read its profiles: its Local State file isn’t in the expected format.")
          case .other(let reason):
            Text(
              "Couldn’t read its Local State file: \(reason). Check it in \((browser.localState.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath), then press Rescan Browsers."
            )
          }
        }
        .font(.system(size: 12))
        .foregroundStyle(Color(.onSurfaceVariant))
      }
      Spacer()
      if failure == .needsFullDiskAccess {
        Button("Open System Settings") {
          PermissionHelper.open(.fullDiskAccess)
        }
        .buttonStyle(SecondaryButtonStyle())
      }
    }
    .padding(16)
  }
}

private struct GeneralSettings: View {
  @Bindable var settings: AppSettings
  let isAccessibilityGranted: Bool
  // Read from the system each time, never stored: the person can also change it in Login Items.
  @Binding var launchAtLogin: LaunchAtLogin
  @State private var launchAtLoginProblem: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      VStack(alignment: .leading, spacing: 4) {
        Text("General & Startup")
          .font(.headlineMd)
          .foregroundStyle(Color(.neutralText))
        Text("Control how Slashie runs in the background and handles switching.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
      }
      VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: 8) {
          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
              Text("Launch Slashie at Login")
                .font(.titleMd)
                .foregroundStyle(Color(.neutralText))
              Text("Keep the menu bar switcher ready whenever you start your Mac.")
                .font(.bodySm)
                .foregroundStyle(Color(.onSurfaceVariant))
            }
            Spacer()
            // A closure, not the method: CI's Swift 6.3.3 crashes in IRGen on the method reference.
            Toggle(
              "Launch Slashie at Login",
              isOn: Binding(get: { launchAtLogin != .off }, set: { setLaunchesAtLogin($0) })
            )
            .toggleStyle(.switch)
            .tint(Color(.primary))
            .labelsHidden()
          }
          if let launchAtLoginProblem {
            HStack(spacing: 12) {
              Label(launchAtLoginProblem, systemImage: "exclamationmark.triangle")
                .font(.bodySm)
                .foregroundStyle(Color(.error))
                .fixedSize(horizontal: false, vertical: true)
              Spacer()
              if launchAtLogin == .awaitingApproval {
                Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                  .buttonStyle(SecondaryButtonStyle())
              }
            }
          }
        }
        .padding(16)
        Divider().overlay(Color(.outlineVariant))
        HStack(spacing: 12) {
          VStack(alignment: .leading, spacing: 4) {
            Text("Show Active Workspace in Menu Bar")
              .font(.titleMd)
              .foregroundStyle(Color(.neutralText))
            Text("Shows the active workspace’s name beside the Slashie icon.")
              .font(.bodySm)
              .foregroundStyle(Color(.onSurfaceVariant))
          }
          Spacer()
          Toggle("Show Active Workspace in Menu Bar", isOn: $settings.showsActiveWorkspaceInMenuBar)
            .toggleStyle(.switch)
            .tint(Color(.primary))
            .labelsHidden()
        }
        .padding(16)
      }
      .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
      .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
      VStack(alignment: .leading, spacing: 12) {
        Text("Switching")
          .font(.titleLg)
          .foregroundStyle(Color(.neutralText))
        VStack(alignment: .leading, spacing: 8) {
          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
              Text("When opening a workspace")
                .font(.titleMd)
                .foregroundStyle(Color(.neutralText))
              Text(
                "Others are the apps and browser profile windows of your other workspaces. Apps a workspace shares are left alone."
              )
              .font(.bodySm)
              .foregroundStyle(Color(.onSurfaceVariant))
              .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Picker("When opening a workspace", selection: $settings.switchBehavior) {
              ForEach(SwitchBehavior.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .labelsHidden()
            .fixedSize()
          }
          if settings.switchBehavior != .keep, !isAccessibilityGranted {
            SwitchAccessibilityNote()
          }
        }
        .padding(16)
        .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
      }
    }
    .padding(24)
    .frame(maxWidth: .infinity, minHeight: 600, alignment: .topLeading)
    .background(Color(.neutralBg))
    .onAppear { readLaunchAtLogin(turningOn: false) }
    // Coming back from System Settings › General › Login Items shows what was changed there.
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in
      readLaunchAtLogin(turningOn: false)
    }
  }

  private func readLaunchAtLogin(turningOn: Bool) {
    launchAtLogin = LaunchAtLogin(
      SMAppService.mainApp.status, after: launchAtLogin, turningOn: turningOn)
    launchAtLoginProblem =
      launchAtLogin == .awaitingApproval
      ? "Turn Slashie on in System Settings › General › Login Items to launch it at login." : nil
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
      if !isOn || launchAtLoginProblem == nil {
        launchAtLoginProblem =
          "Couldn’t \(isOn ? "turn on" : "turn off") launch at login: \(error.localizedDescription)"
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
    VStack(alignment: .leading, spacing: 24) {
      VStack(alignment: .leading, spacing: 4) {
        Text("Keyboard Shortcuts")
          .font(.headlineMd)
          .foregroundStyle(Color(.neutralText))
        Text("Global hotkeys work from any macOS app.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
      }
      ScrollView {
        VStack(spacing: 0) {
          HStack {
            Text("Open Quick Switcher")
              .font(.system(size: 14))
              .foregroundStyle(Color(.neutralText))
            Spacer()
            HotkeyRecorder(
              owner: .quickSwitcher, name: "Quick Switcher",
              hotkey: hub.settings.quickSwitcherHotkey, hub: hub)
          }
          .padding(16)
          Divider().overlay(Color(.outlineVariant))
          if hub.store.workspaces.isEmpty {
            Text("No workspaces yet. Each workspace you create gets a hotkey here.")
              .font(.bodySm)
              .foregroundStyle(Color(.onSurfaceVariant))
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(16)
          }
          ForEach(hub.store.workspaces) { workspace in
            if workspace.id != hub.store.workspaces.first?.id {
              Divider().overlay(Color(.outlineVariant))
            }
            HStack {
              Text(verbatim: "Launch \(workspace.name)")
                .font(.system(size: 14))
                .foregroundStyle(Color(.neutralText))
                .lineLimit(1)
              Spacer()
              HotkeyRecorder(
                owner: .workspace(workspace.id), name: workspace.name, hotkey: workspace.hotkey,
                hub: hub)
            }
            .padding(16)
          }
        }
        .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
      }
    }
    .padding(24)
    .frame(minHeight: 600, alignment: .top)
    .background(Color(.neutralBg))
  }
}
