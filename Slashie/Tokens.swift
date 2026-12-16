import SwiftUI

// DESIGN.md's app-owned type token. System colours and text styles go by their own names
// (`Color.accentColor`, `.secondary`, `.title2`); the app-owned colours are the colour sets in
// Assets.xcassets (`Color(.card)`).
extension Font {
  static let tileTitle = Font.system(size: 20, weight: .semibold)
}
