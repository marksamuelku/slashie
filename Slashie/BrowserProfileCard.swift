import SwiftUI

/// The inspector's card for picking the browser profile a workspace opens its tabs in.
struct BrowserProfileCard: View {
  @Binding var browserProfile: BrowserTarget?
  let hub: Hub

  @Environment(\.openSettings) private var openSettings

  @State private var browsers = ChromiumBrowser.detectInstalled()

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 4) {
        Text("Browser Profile").font(.titleMd).foregroundStyle(Color(.neutralText))
        Text("Opens each launch group’s tabs in one new window of this profile.")
          .font(.bodySm)
          .foregroundStyle(Color(.onSurfaceVariant))
      }
      Picker("Browser Profile", selection: $browserProfile) {
        Text("None").tag(BrowserTarget?.none)
        ForEach(browsers, id: \.browser) { detected in
          if case .success(let profiles) = detected.profiles {
            ForEach(profiles, id: \.directory) { profile in
              Text("\(detected.browser.rawValue) · \(profile.name)")
                .tag(
                  BrowserTarget?.some(
                    .chromium(detected.browser, profileDirectory: profile.directory)))
            }
          }
        }
        // The saved profile stays selectable after it disappears, so the picker doesn't go blank.
        if case .chromium(let browser, let directory) = browserProfile, savedProblem != nil {
          Text("\(browser.rawValue) · \(directory)").tag(browserProfile)
        }
        Text("Safari · Default").tag(BrowserTarget?.some(.safari))
      }
      .labelsHidden()
      if let warning {
        VStack(alignment: .leading, spacing: 4) {
          // Under the picker, not in its label: the 288 pt inspector cuts a long label short.
          Label(warning.message, systemImage: "exclamationmark.triangle")
            .font(.bodySm)
            .foregroundStyle(Color(.warning))
          // Only where Settings explains the line: it shows unreadable browsers, nothing else.
          if warning.isExplainedInSettings {
            Button("Show in Settings") {
              hub.settingsTab = .browsers
              openSettings()
            }
            .buttonStyle(SecondaryButtonStyle())
          }
        }
      }
    }
    // The full inspector width, like the Hotkey card above it, whatever its text needs.
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(12)
    .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
    // A profile added in the browser, or Full Disk Access granted, shows on return.
    .onReceive(
      NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
    ) { _ in
      browsers = ChromiumBrowser.detectInstalled()
    }
  }

  private var warning: (message: String, isExplainedInSettings: Bool)? {
    if let savedProblem { return savedProblem }
    let someUnreadable = browsers.contains {
      if case .failure = $0.profiles { true } else { false }
    }
    return someUnreadable ? ("Some browsers’ profiles can’t be read.", true) : nil
  }

  /// Why the saved Chromium profile isn't among the detected ones; nil when it is.
  private var savedProblem: (message: String, isExplainedInSettings: Bool)? {
    guard case .chromium(let browser, let directory) = browserProfile else { return nil }
    switch browsers.first(where: { $0.browser == browser })?.profiles {
    case .failure: return ("Can’t read \(browser.rawValue)’s profiles to find this one.", true)
    case .success(let profiles) where profiles.contains(where: { $0.directory == directory }):
      return nil
    case .success, nil:
      return browser.isInstalled
        ? ("This profile no longer exists in \(browser.rawValue).", false)
        : ("\(browser.rawValue) isn’t installed.", false)
    }
  }
}
