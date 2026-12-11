import SwiftUI

// Type tokens from DESIGN.md. Colour tokens are the colour sets in Assets.xcassets: write
// `Color(.primary)`, never a bare `.primary`, which is SwiftUI's own label style.
extension Font {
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
