import SwiftUI

struct SettingsView: View {
  let hub: Hub

  var body: some View {
    TabView {
      Tab("Browser Profiles", systemImage: "globe") {
        BrowserProfilesSettings(workspaces: hub.store.workspaces)
      }
      Tab("Shortcuts", systemImage: "keyboard") {
        ShortcutsSettings(hub: hub)
      }
    }
    .frame(width: 896)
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
          if browsers.isEmpty {
            ProfileRow(
              symbol: "magnifyingglass", title: "No Chrome, Brave or Edge Profiles Found",
              detail: "Install or open one to give workspaces their own browser profile.",
              dimmed: true, usedBy: [])
            Divider().overlay(Color(.outlineVariant))
          }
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
            symbol: "safari", title: "Safari · Default", detail: "Default Profile · URLs only",
            dimmed: true, usedBy: workspaces(using: .safari))
        }
        .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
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
        .font(.system(size: 12, weight: .medium, design: .monospaced))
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
      }
    }
    .padding(16)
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
              HotkeyRecorder(workspace: workspace, hub: hub)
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
