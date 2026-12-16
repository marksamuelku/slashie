import SwiftUI

/// The Welcome screen's loop: clicking a workspace chip fills a small desktop with that job's apps
/// and browser tabs. Decorative, so hidden from VoiceOver; still on Client A under Reduce Motion.
struct WelcomeAnimation: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// Nil is the empty desktop the loop starts from.
  @State private var shown: Client?

  private var client: Client? { reduceMotion ? .a : shown }

  var body: some View {
    VStack(spacing: 14) {
      HStack(spacing: 10) {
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
    return HStack(spacing: 6) {
      Image(systemName: chip.symbol).foregroundStyle(Color.accentColor)
      Text(chip.name)
    }
    .font(.callout)
    .padding(.horizontal, 11)
    .frame(height: 26)
    .background(.fill.tertiary, in: .capsule)
    .overlay(
      Capsule().strokeBorder(
        isHighlighted ? Color.accentColor : Color(nsColor: .separatorColor),
        lineWidth: isHighlighted ? 2 : 1)
    )
    .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: isHighlighted)
  }

  private var desktop: some View {
    VStack(spacing: 0) {
      Rectangle().fill(.bar).frame(height: 14)
      ZStack {
        ForEach(Client.allCases, id: \.self) { windows(of: $0) }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(width: 420, height: 200)
    // Stands in for a desktop picture.
    .background(
      LinearGradient(
        colors: [.indigo.opacity(0.45), .purple.opacity(0.3), .teal.opacity(0.4)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    )
    .clipShape(.rect(cornerRadius: 12))
    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(nsColor: .separatorColor)))
  }

  /// Every client's windows stay in the tree, so one leaving and the next arriving animate at once.
  private func windows(of owner: Client) -> some View {
    let isIn = client == owner
    return HStack(alignment: .top, spacing: 24) {
      VStack(spacing: 10) {
        ForEach(Array(owner.apps.enumerated()), id: \.offset) { index, app in
          Image(systemName: app.symbol)
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(app.color.gradient, in: .rect(cornerRadius: 10))
            .shadow(color: .black.opacity(0.3), radius: 0.5, y: 0.5)
            .sliding(in: isIn, order: index, reduceMotion: reduceMotion)
        }
      }
      browser(tabs: owner.tabs)
        .sliding(in: isIn, order: owner.apps.count, reduceMotion: reduceMotion)
    }
  }

  private func browser(tabs: [(title: String, color: Color)]) -> some View {
    VStack(spacing: 0) {
      HStack(spacing: 4) {
        ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
          HStack(spacing: 4) {
            Text(tab.title.prefix(1))
              .font(.system(size: 6, weight: .bold))
              .foregroundStyle(.white)
              .frame(width: 10, height: 10)
              .background(tab.color, in: .rect(cornerRadius: 3))
            Text(tab.title).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
          }
          .padding(.horizontal, 6)
          .frame(maxWidth: .infinity, minHeight: 18, alignment: .leading)
          .background(.primary.opacity(index == 0 ? 0.1 : 0.05), in: .rect(cornerRadius: 5))
        }
      }
      .padding(6)
      Spacer()
    }
    .frame(width: 248, height: 144)
    .background(Color(nsColor: .windowBackgroundColor), in: .rect(cornerRadius: 8))
    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color(nsColor: .separatorColor)))
    .shadow(color: .black.opacity(0.3), radius: 12, y: 8)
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

    /// Generic glyph tiles: the Hard limits rule out real apps' icons.
    var apps: [(symbol: String, color: Color)] {
      switch self {
      case .a: [("envelope", .blue), ("calendar", .red), ("message", .purple)]
      case .b: [("doc.text", .orange), ("chart.bar", .green), ("paintbrush", .pink)]
      }
    }

    var tabs: [(title: String, color: Color)] {
      switch self {
      case .a: [("Tasks", .blue), ("Invoices", .green), ("Staging", .orange)]
      case .b: [("Roadmap", .indigo), ("Designs", .pink), ("Support", .teal)]
      }
    }
  }
}

extension View {
  /// Enters with `surface-enter`, `order` steps behind the first, once the last client's windows
  /// have left with `surface-exit`.
  fileprivate func sliding(in isIn: Bool, order: Int, reduceMotion: Bool) -> some View {
    opacity(isIn ? 1 : 0)
      .offset(y: isIn ? 0 : 12)
      .animation(
        reduceMotion
          ? nil
          : isIn
            ? .timingCurve(0.2, 0, 0, 1, duration: 0.18).delay(0.12 + 0.08 * Double(order))
            : .timingCurve(0.3, 0, 1, 1, duration: 0.12),
        value: isIn)
  }
}
