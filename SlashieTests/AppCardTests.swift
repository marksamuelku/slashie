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
    ("HTTP://Example.COM/Board", "http://Example.COM/Board"),
  ])
  func `display name drops https and lowercases http`(url: String, expected: String) throws {
    #expect(try #require(URL(string: url)).displayName == expected)
  }

  @Test(arguments: [
    ("https://example.com/?k=%aB", "example.com/?k=%aB"),
    ("https://example.com/?k=%25aB", "example.com/?k=%25aB"),
    ("https://example.com/?q=100%25", "example.com/?q=100%"),
    ("https://example.com/#%aB", "example.com/#%aB"),
    ("https://example.com/p%aB", "example.com/p%aB"),
    ("https://example.com/p%aB/", "example.com/p%aB/"),
    ("https://example.com/?k=%C3%A9", "example.com/?k=é"),
  ])
  func `display name keeps a part whose escapes aren't UTF-8`(url: String, expected: String)
    throws
  {
    #expect(try #require(URL(string: url)).displayName == expected)
  }
}
