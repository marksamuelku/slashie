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
    ("https://example.com/#a%23%aB", "example.com/#a%23%aB"),
    ("https://example.com/p%aB", "example.com/p%aB"),
    ("https://example.com/p%aB/", "example.com/p%aB/"),
    ("https://example.com/?k=%C3%A9", "example.com/?k=é"),
  ])
  func `display name keeps a part whose escapes aren't UTF-8`(url: String, expected: String)
    throws
  {
    #expect(try #require(URL(string: url)).displayName == expected)
  }

  @Test(arguments: [
    ("https://example.com/wiki/C%23", "https://example.com/wiki/C#"),
    ("https://example.com/?q=a%26b=1", "https://example.com/?q=a&b=1"),
    ("https://example.com/a%3Fb", "https://example.com/a?b"),
    ("https://example.com/?q=a%2Bb", "https://example.com/?q=a+b"),
    ("https://example.com/wiki/C%2523", "https://example.com/wiki/C%23"),
    ("https://example.com/a%2F", "https://example.com/a"),
    ("https://example.com/a%2f/", "https://example.com/a//"),
    ("https://example.com/#a%2523b", "https://example.com/#a#b"),
  ])
  func `display name tells an encoded reserved character from a plain one`(
    encoded: String, plain: String
  ) throws {
    #expect(try #require(URL(string: encoded)).displayName == encoded.dropFirst(8))
    #expect(try #require(URL(string: plain)).displayName == plain.dropFirst(8))
  }
}
