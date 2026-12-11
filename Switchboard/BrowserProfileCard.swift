import SwiftUI

/// The inspector's card for picking the browser profile a workspace opens its tabs in.
struct BrowserProfileCard: View {
  @Binding var browserProfile: BrowserTarget?

  @State private var browsers = ChromiumBrowser.detectInstalled()

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 4) {
        Text("Browser Profile").font(.titleMd).foregroundStyle(Color(.neutralText))
        Text("Opens the workspace’s tabs in one new window of this profile.")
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
        if case .chromium(let browser, let directory) = browserProfile,
          let missing = missingLabel(browser, directory)
        {
          Text("\(browser.rawValue) · \(directory) (\(missing))").tag(browserProfile)
        }
        Text("Safari · Default").tag(BrowserTarget?.some(.safari))
      }
      .labelsHidden()
      if browsers.contains(where: { if case .failure = $0.profiles { true } else { false } }) {
        VStack(alignment: .leading, spacing: 4) {
          Label("Some browsers’ profiles can’t be read.", systemImage: "exclamationmark.triangle")
            .font(.bodySm)
            .foregroundStyle(Color(.warning))
          SettingsLink { Text("Show in Settings") }
            .font(.bodySm)
        }
      }
    }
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

  /// Nil when the saved profile is listed.
  private func missingLabel(_ browser: ChromiumBrowser, _ directory: String) -> String? {
    switch browsers.first(where: { $0.browser == browser })?.profiles {
    case .failure: "can’t read profiles"
    case .success(let profiles) where profiles.contains(where: { $0.directory == directory }): nil
    case .success, nil: "not found"
    }
  }
}
