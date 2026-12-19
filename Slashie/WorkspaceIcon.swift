import SwiftUI

/// The optional colour of a workspace's symbol, saved by name. None is the accent colour, which
/// isn't the same as blue: it follows the person's own.
enum IconColor: String, Codable, CaseIterable {
  case blue, purple, orange, green

  var color: Color {
    switch self {
    case .blue: Color(nsColor: .systemBlue)
    case .purple: Color(nsColor: .systemPurple)
    case .orange: Color(nsColor: .systemOrange)
    case .green: Color(nsColor: .systemGreen)
    }
  }

  var label: String {
    switch self {
    case .blue: "Blue"
    case .purple: "Purple"
    case .orange: "Orange"
    case .green: "Green"
    }
  }
}

/// A workspace's symbol in its icon colour, on a neutral tile that never takes the colour.
struct WorkspaceIconTile: View {
  let icon: String
  let color: IconColor?
  let size: CGFloat
  let symbolSize: CGFloat

  var body: some View {
    Image(systemName: icon)
      .font(.system(size: symbolSize))
      .foregroundStyle(color?.color ?? .accentColor)
      .frame(width: size, height: size)
      // `icon-tile`: 14 pt on the editor's 56 pt tile.
      .cardBackground(cornerRadius: size / 4)
  }
}
