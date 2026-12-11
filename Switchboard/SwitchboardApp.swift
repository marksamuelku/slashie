import SwiftUI

@main
struct SwitchboardApp: App {
  var body: some Scene {
    WindowGroup("Switchboard") {
      ContentView()
    }
    Settings {
      SettingsView()
    }
  }
}

struct ContentView: View {
  var body: some View {
    Text(AppInfo.name)
      .font(.title)
      .frame(minWidth: 480, minHeight: 320)
  }
}

enum AppInfo {
  static let name = "Switchboard"
}
