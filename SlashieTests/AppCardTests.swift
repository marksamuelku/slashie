import Foundation
import Testing

@testable import Slashie

struct AppCardTests {
  @Test(arguments: [
    ("https://example.com/", "example.com"),
    ("https://example.com/board", "example.com/board"),
    ("https://example.com/board/", "example.com/board/"),
    ("https://example.com/board/#f", "example.com/board/#f"),
  ])
  func `display name keeps a trailing slash on a path`(url: String, expected: String) throws {
    #expect(try #require(URL(string: url)).displayName == expected)
  }

  @Test(arguments: [
    ("HTTPS://example.com/board", "example.com/board"),
    ("http://example.com/board", "http://example.com/board"),
  ])
  func `display name drops only an https scheme`(url: String, expected: String) throws {
    #expect(try #require(URL(string: url)).displayName == expected)
  }
}
