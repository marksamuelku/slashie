import SwiftUI

// DESIGN.md's app-owned tokens. System colours and text styles go by their own names
// (`Color.accentColor`, `.secondary`, `.title2`). Colour tokens are the colour sets in
// Assets.xcassets: write `Color(.primary)`, never a bare `.primary`, which is SwiftUI's own label
// style. Tokens DESIGN.md lists as legacy go as each surface is restyled.
extension Font {
  static let tileTitle = Font.system(size: 20, weight: .semibold)

  static let headlineLg = Font.system(size: 24, weight: .bold)
  static let headlineMd = Font.system(size: 20, weight: .semibold)
  static let titleLg = Font.system(size: 16, weight: .semibold)
  static let titleMd = Font.system(size: 14, weight: .semibold)
  static let bodySm = Font.system(size: 12)
  static let labelLg = Font.system(size: 13, weight: .semibold)
  static let labelSm = Font.system(size: 11, weight: .semibold)
  static let monoSm = Font.system(size: 12, weight: .medium, design: .monospaced)
}

/// The one main action per view.
struct PrimaryButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.labelLg)
      .foregroundStyle(Color(.onPrimary))
      .padding(.vertical, 8)
      .padding(.horizontal, 16)
      .background(Color(.primary), in: .rect(cornerRadius: 6))
      .opacity(configuration.isPressed || !isEnabled ? 0.7 : 1)
  }
}

/// A button beside or below the primary one, or one of several equal actions.
struct SecondaryButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.labelLg)
      .foregroundStyle(Color(.neutralText))
      .padding(.vertical, 8)
      .padding(.horizontal, 12)
      .background(Color(.surfaceContainerLowest), in: .rect(cornerRadius: 6))
      .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(.outlineVariant)))
      .opacity(configuration.isPressed || !isEnabled ? 0.7 : 1)
  }
}

/// An action chip ("Add App"): a pill with its symbol in `primary`.
struct ChipButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    Chip(configuration: configuration)
  }

  private struct Chip: View {
    let configuration: Configuration
    @State private var isHovered = false

    var body: some View {
      configuration.label
        .labelStyle(ChipLabelStyle())
        .font(.labelLg)
        .foregroundStyle(Color(.neutralText))
        .padding(.vertical, 4)
        .padding(.horizontal, 12)
        .background(Color(.surfaceContainerLowest), in: .capsule)
        .overlay(
          Capsule().strokeBorder(isHovered ? Color(.primary) : Color(.outlineVariant))
        )
        .contentShape(.capsule)
        .opacity(configuration.isPressed ? 0.6 : 1)
        .onHover { isHovered = $0 }
    }
  }

  private struct ChipLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
      HStack(spacing: 4) {
        configuration.icon.foregroundStyle(Color(.primary))
        configuration.title
      }
    }
  }
}

/// An icon-only button: a 32 pt square hit area around the symbol.
struct IconButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    IconButton(configuration: configuration)
  }

  private struct IconButton: View {
    let configuration: Configuration
    @State private var isHovered = false

    var body: some View {
      configuration.label
        .foregroundStyle(Color(.onSurfaceVariant))
        .frame(width: 32, height: 32)
        .background(
          isHovered ? Color(.surfaceContainerHighest) : .clear, in: .rect(cornerRadius: 6)
        )
        .contentShape(.rect)
        .opacity(configuration.isPressed ? 0.6 : 1)
        .onHover { isHovered = $0 }
    }
  }
}
