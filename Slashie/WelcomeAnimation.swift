import SwiftUI

/// The Welcome screen's loop: clicking a workspace chip fills a small desktop with that job's apps
/// and browser tabs. Decorative, so hidden from VoiceOver; still on Client A under Reduce Motion.
struct WelcomeAnimation: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// Nil is the empty desktop the loop starts from.
  @State private var shown: Client?

  private var client: Client? { reduceMotion ? .a : shown }

  var body: some View {
    VStack(spacing: 16) {
      HStack(spacing: 8) {
        ForEach(Client.allCases, id: \.self) { chip($0) }
      }
      desktop
    }
    .accessibilityHidden(true)
    .task(id: reduceMotion) {
      guard !reduceMotion else { return }
      // About 6 s a loop: a beat of empty desktop, then each client's windows in turn.
      let beats: [(Client?, Duration)] = [
        (nil, .seconds(0.8)), (.a, .seconds(2.6)), (.b, .seconds(2.6)),
      ]
      do {
        while true {
          for (client, hold) in beats {
            shown = client
            try await Task.sleep(for: hold)
          }
        }
      } catch {}
    }
  }

  private func chip(_ chip: Client) -> some View {
    let isHighlighted = client == chip
    return Label(chip.name, systemImage: chip.symbol)
      .font(.labelLg)
      .foregroundStyle(Color(.neutralText))
      .padding(.vertical, 4)
      .padding(.horizontal, 12)
      .background(Color(.surfaceContainerLowest), in: .capsule)
      .overlay(
        Capsule().strokeBorder(
          isHighlighted ? Color(.primary) : Color(.outlineVariant), lineWidth: isHighlighted ? 2 : 1
        )
      )
      .animation(reduceMotion ? nil : .stateChange, value: isHighlighted)
  }

  private var desktop: some View {
    VStack(spacing: 0) {
      Rectangle().fill(Color(.surfaceContainerHigh)).frame(height: 14)
      ZStack {
        ForEach(Client.allCases, id: \.self) { windows(of: $0) }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(width: 420, height: 200)
    .background(Color(.surfaceContainer))
    .clipShape(.rect(cornerRadius: 12))
    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(.outlineVariant)))
  }

  /// Every client's windows stay in the tree, so one leaving and the next arriving animate at once.
  private func windows(of owner: Client) -> some View {
    let isIn = client == owner
    return HStack(alignment: .top, spacing: 24) {
      VStack(spacing: 10) {
        ForEach(Array(owner.apps.enumerated()), id: \.offset) { index, symbol in
          Image(systemName: symbol)
            .font(.system(size: 18))
            .foregroundStyle(Color(.onSecondaryContainer))
            .frame(width: 40, height: 40)
            .background(Color(.secondaryContainer), in: .rect(cornerRadius: 10))
            .sliding(in: isIn, order: index, reduceMotion: reduceMotion)
        }
      }
      browser(tabs: owner.tabs)
        .sliding(in: isIn, order: owner.apps.count, reduceMotion: reduceMotion)
    }
  }

  private func browser(tabs: [String]) -> some View {
    VStack(spacing: 0) {
      HStack(spacing: 4) {
        ForEach(tabs, id: \.self) { tab in
          HStack(spacing: 4) {
            Circle().fill(Color(.primary)).frame(width: 6, height: 6)
            Text(tab).font(.labelSm).foregroundStyle(Color(.onSurfaceVariant)).lineLimit(1)
          }
          .padding(.horizontal, 6)
          .frame(maxWidth: .infinity, minHeight: 18, alignment: .leading)
          .background(Color(.surfaceContainerHigh), in: .rect(cornerRadius: 4))
        }
      }
      .padding(6)
      Spacer()
    }
    .frame(width: 270, height: 140)
    .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 8))
    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(.outlineVariant)))
  }

  private enum Client: CaseIterable {
    case a, b

    var name: String {
      switch self {
      case .a: "Client A"
      case .b: "Client B"
      }
    }

    var symbol: String {
      switch self {
      case .a: "briefcase"
      case .b: "building.2"
      }
    }

    var apps: [String] {
      switch self {
      case .a: ["envelope", "calendar", "message"]
      case .b: ["doc.text", "chart.bar", "paintbrush"]
      }
    }

    var tabs: [String] {
      switch self {
      case .a: ["Tasks", "Invoices", "Staging"]
      case .b: ["Roadmap", "Designs", "Support"]
      }
    }
  }
}

extension Animation {
  fileprivate static let stateChange = Animation.easeOut(duration: 0.1)
  fileprivate static let surfaceEnter = Animation.timingCurve(0.2, 0, 0, 1, duration: 0.18)
  fileprivate static let surfaceExit = Animation.timingCurve(0.3, 0, 1, 1, duration: 0.12)
}

extension View {
  /// Enters with `surface-enter`, `order` steps behind the first, once the last client's windows
  /// have left with `surface-exit`.
  fileprivate func sliding(in isIn: Bool, order: Int, reduceMotion: Bool) -> some View {
    opacity(isIn ? 1 : 0)
      .offset(y: isIn ? 0 : 12)
      .animation(
        reduceMotion
          ? nil : isIn ? .surfaceEnter.delay(0.12 + 0.08 * Double(order)) : .surfaceExit,
        value: isIn)
  }
}
