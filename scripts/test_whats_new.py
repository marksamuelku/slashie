"""Runs scripts/whats_new.py against fixture notes in a throwaway repository.

Usage: python3 -I scripts/test_whats_new.py
"""

import pathlib
import re
import struct
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "whats_new.py"
PAGE = """<main class="page">
    <div class="prose">
      <p>Hand-written entry</p>
    </div>
  </main>
"""
INSTALL = '<a class="btn" id="dmg" href="https://github.com/marksamuelku/slashie/releases/latest">Download</a>\n'


class WhatsNewTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.notes = pathlib.Path(temp.name)
        self.page = self.notes / "whats-new.html"
        self.page.write_text(PAGE, encoding="utf-8")
        self.install = self.notes / "install.html"
        self.install.write_text(INSTALL, encoding="utf-8")
        git = ["git", "-C", temp.name, "-c", "user.name=t", "-c", "user.email=t@t"]
        subprocess.run([*git, "init", "-q"], check=True)
        subprocess.run([*git, "-c", "commit.gpgsign=false", "commit", "-q", "--allow-empty", "-m", "c"], check=True)
        for tag in ["v0.9.0", "v0.10.0", "v1.0.0"]:
            subprocess.run([*git, "tag", tag], check=True)

    def run_script(self, notes, folder=None, options=()):
        for name, text in notes.items():
            (self.notes / name).write_text(text, encoding="utf-8")
        return subprocess.run(
            [sys.executable, "-I", SCRIPT, folder or self.notes, self.page, *options],
            capture_output=True,
            text=True,
        )

    def test_lists_tagged_notes_newest_first(self):
        result = self.run_script({
            "v0.9.0.md": "### Fixes\n- Older.\n",
            "v0.10.0.md": "### Fixes\n- Newer.\n",
            "v1.1.0.md": "### Fixes\n- Not tagged.\n",
        })
        self.assertEqual(result.returncode, 0, result.stderr)
        page = self.page.read_text(encoding="utf-8")
        self.assertLess(page.index('id="v0.10.0"'), page.index('id="v0.9.0"'))
        self.assertIn('href="https://github.com/marksamuelku/slashie/releases/tag/v0.10.0"', page)
        self.assertNotIn("v1.1.0", page)
        self.assertNotIn("Hand-written entry", page)

    def test_lists_only_published_releases_when_given_them(self):
        notes = {"v0.9.0.md": "- Older.\n", "v0.10.0.md": "- Newer.\n", "v1.0.0.md": "- Tagged only.\n"}
        for published, listed in [
            ("v0.9.0 2020-01-01\nv0.10.0 2020-01-02", ["v0.10.0", "v0.9.0"]), ("", []),
        ]:
            with self.subTest(published=published):
                result = self.run_script(notes, options=["--released", published])
                self.assertEqual(result.returncode, 0, result.stderr)
                page = self.page.read_text(encoding="utf-8")
                self.assertEqual(re.findall(r'<h2 id="([^"]+)"', page), listed)

    def test_links_the_newest_published_disk_image(self):
        notes = {"v0.9.0.md": "- Older.\n", "v0.10.0.md": "- Newer.\n", "v1.0.0.md": "- Tagged only.\n"}
        for published, version in [("v0.9.0 2026-12-01", "0.9.0"), ("v0.10.0 2026-12-02\nv0.9.0 2026-12-01", "0.10.0")]:
            with self.subTest(version):
                result = self.run_script(notes, options=["--released", published])
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn(
                    f'href="https://github.com/marksamuelku/slashie/releases/download/v{version}/Slashie-{version}.dmg"',
                    self.install.read_text(encoding="utf-8"),
                )

    def test_keeps_the_download_link_with_nothing_released(self):
        result = self.run_script({"v1.0.0.md": "- One.\n"}, options=["--released", ""])
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.install.read_text(encoding="utf-8"), INSTALL)

    def test_fails_without_a_download_link_to_fill(self):
        self.install.write_text("<p>No link</p>", encoding="utf-8")
        result = self.run_script({"v1.0.0.md": "- One.\n"})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("install.html: no download link to fill", result.stderr)

    def test_dates_a_release_by_its_published_day_not_its_tag(self):
        result = self.run_script({"v1.0.0.md": "- One.\n"}, options=["--released", "v1.0.0 2020-01-02"])
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("<span>2 January 2020</span>", self.page.read_text(encoding="utf-8"))

    def test_converts_inline_markdown_and_escapes_html(self):
        result = self.run_script({
            "v1.0.0.md": "### A & B\n"
            "- **Bold `<code>`:** see [the site](https://example.com/?a=1&b=2) <b>raw</b>\n",
        })
        self.assertEqual(result.returncode, 0, result.stderr)
        page = self.page.read_text(encoding="utf-8")
        self.assertIn("<h3>A &amp; B</h3>", page)
        self.assertIn(
            "<li><strong>Bold <code>&lt;code&gt;</code>:</strong> see "
            '<a href="https://example.com/?a=1&amp;b=2">the site</a> &lt;b&gt;raw&lt;/b&gt;</li>',
            page,
        )

    def test_keeps_lone_brackets_as_text(self):
        result = self.run_script({"v1.0.0.md": "- Show All Workspaces (⌘[) goes back, ⌘] forward.\n"})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("<li>Show All Workspaces (⌘[) goes back, ⌘] forward.</li>", self.page.read_text(encoding="utf-8"))

    def test_keeps_a_lone_bracket_out_of_a_later_link(self):
        result = self.run_script({"v1.0.0.md": "- Press ⌘[ to go back, see [docs](https://x.com).\n"})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(
            '<li>Press ⌘[ to go back, see <a href="https://x.com">docs</a>.</li>',
            self.page.read_text(encoding="utf-8"),
        )

    def test_keeps_parentheses_in_a_link(self):
        result = self.run_script({"v1.0.0.md": "- [wiki](https://en.wikipedia.org/wiki/Foo_(bar)) here\n"})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(
            '<li><a href="https://en.wikipedia.org/wiki/Foo_(bar)">wiki</a> here</li>',
            self.page.read_text(encoding="utf-8"),
        )

    def test_keeps_tildes_that_strike_nothing(self):
        result = self.run_script({"v1.0.0.md": "- ~2 s instead of ~10 s, in ~/Library.\n"})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("<li>~2 s instead of ~10 s, in ~/Library.</li>", self.page.read_text(encoding="utf-8"))

    def test_fails_on_a_file_the_app_reads_differently(self):
        for case, data, message in [
            ("not UTF-8", b"- caf\xe9\n", "v1.0.0.md: not UTF-8"),
            ("byte order mark", "\ufeff### Fixes\n- One.\n".encode(), "byte order mark"),
        ]:
            with self.subTest(case):
                (self.notes / "v1.0.0.md").write_bytes(data)
                result = self.run_script({})
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(message, result.stderr)
                self.assertNotIn("Traceback", result.stderr)

    def test_reports_a_bad_page_without_a_traceback(self):
        (self.notes / "v1.0.0.md").write_text("- One.\n", encoding="utf-8")
        for case, page in [("missing", self.notes / "missing.html"), ("folder", self.notes)]:
            with self.subTest(case):
                result = subprocess.run(
                    [sys.executable, "-I", SCRIPT, self.notes, page], capture_output=True, text=True
                )
                self.assertTrue(result.stderr.startswith("error: "), result.stderr)

    def test_fails_on_empty_notes(self):
        result = self.run_script({"v1.0.0.md": "\n"})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("v1.0.0.md: empty notes", result.stderr)

    def test_reports_bad_input_without_a_traceback(self):
        cases = {
            "a notes file not named for a release tag": (self.notes, {"vnext.md": "- Fine.\n"}, "vnext.md"),
            "a folder outside git": (self.notes / "plain", {}, "can't read tags"),
            "a missing folder": (self.notes / "missing", {}, "no such folder"),
        }
        (self.notes / "plain").mkdir()
        (self.notes / "plain" / ".git").write_text("not a repository")
        for case, (folder, notes, message) in cases.items():
            with self.subTest(case):
                result = self.run_script(notes, folder)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn(message, result.stderr)
                self.assertNotIn("Traceback", result.stderr)

    def write_images(self, *files, folder="v1.0.0"):
        (self.notes / folder).mkdir(exist_ok=True)
        for name in files:
            png = b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR" + struct.pack(">II", 1040, 600)
            (self.notes / folder / name).write_bytes(png)

    def test_shows_an_image_inside_its_bullet(self):
        self.write_images("tiles.png", "tiles-dark.png")
        result = self.run_script({
            "v1.0.0.md": "### Tiles\n- Bigger.\n![\"Day Job\" & more](v1.0.0/tiles.png)\n- Next.\n",
        })
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn(
            "<li>Bigger."
            '<picture><source srcset="releases/v1.0.0/tiles-dark.png" media="(prefers-color-scheme: dark)">'
            '<img src="releases/v1.0.0/tiles.png" alt="&quot;Day Job&quot; &amp; more"'
            ' width="520" height="300" loading="lazy"></picture></li>\n          <li>Next.</li>',
            self.page.read_text(encoding="utf-8"),
        )
        for name in ["tiles.png", "tiles-dark.png"]:
            self.assertTrue((self.page.parent / "releases/v1.0.0" / name).is_file(), name)

    def test_copies_no_images_of_an_unlisted_release(self):
        self.write_images("tiles.png", "tiles-dark.png", folder="v2.0.0")
        result = self.run_script({"v2.0.0.md": "- Bigger.\n![Tiles](v2.0.0/tiles.png)\n"})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((self.page.parent / "releases").exists())

    def test_names_a_missing_image_file(self):
        for present, missing in [("tiles-dark.png", "tiles.png"), ("tiles.png", "tiles-dark.png")]:
            with self.subTest(missing=missing):
                self.write_images(present)
                (self.notes / "v1.0.0" / missing).unlink(missing_ok=True)
                result = self.run_script({"v1.0.0.md": "- Bigger.\n![Tiles](v1.0.0/tiles.png)\n"})
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("v1.0.0.md:2", result.stderr)
                self.assertIn(f"v1.0.0/{missing}", result.stderr)
                self.assertEqual(self.page.read_text(encoding="utf-8"), PAGE)

    def test_names_an_image_file_that_is_not_a_png(self):
        for damaged in ["tiles.png", "tiles-dark.png"]:
            with self.subTest(damaged=damaged):
                self.write_images("tiles.png", "tiles-dark.png")
                (self.notes / "v1.0.0" / damaged).write_text("not a picture, but longer than a PNG header")
                result = self.run_script({"v1.0.0.md": "- Bigger.\n![Tiles](v1.0.0/tiles.png)\n"})
                self.assertNotEqual(result.returncode, 0)
                self.assertRegex(result.stderr, rf"^error: .*v1\.0\.0\.md:2: .*v1\.0\.0/{damaged} is not a PNG$")
                self.assertEqual(self.page.read_text(encoding="utf-8"), PAGE)

    def test_fails_on_an_image_line_out_of_format(self):
        self.write_images("tiles.png", "tiles-dark.png")
        self.write_images("tiles.png", "tiles-dark.png", folder="v0.9.0")
        image = "![Tiles](v1.0.0/tiles.png)"
        for case, notes in {
            "no alt text": "- One.\n![ ](v1.0.0/tiles.png)\n",
            "Markdown in the alt text": "- One.\n![**Tiles**](v1.0.0/tiles.png)\n",
            "another release's image": "- One.\n![Tiles](v0.9.0/tiles.png)\n",
            "another host": "- One.\n![Tiles](https://example.com/tiles.png)\n",
            "a path out of the folder": "- One.\n![Tiles](v1.0.0/../tiles.png)\n",
            "text after it": f"- One.\n{image} more\n",
            "under a heading": f"### Tiles\n{image}\n",
            "two on one bullet": f"- One.\n{image}\n{image}\n",
        }.items():
            with self.subTest(case):
                result = self.run_script({"v1.0.0.md": notes})
                self.assertNotEqual(result.returncode, 0)
                self.assertRegex(result.stderr, r"^error: .*v1\.0\.0\.md:[23]: ")
                self.assertEqual(self.page.read_text(encoding="utf-8"), PAGE)

    def test_fails_on_untagged_notes_too(self):
        result = self.run_script({"v1.0.0.md": "- Fine.\n", "v2.0.0.md": "- Fine.\n1. Numbered\n"})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("v2.0.0.md:2", result.stderr)
        self.assertEqual(self.page.read_text(encoding="utf-8"), PAGE)

    def test_keeps_underscores_inside_words(self):
        result = self.run_script({"v1.0.0.md": "- snake_case stays.\n"})
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("<li>snake_case stays.</li>", self.page.read_text(encoding="utf-8"))

    def test_rerun_changes_nothing(self):
        self.run_script({"v1.0.0.md": "### Fixes\n- One.\n"})
        once = self.page.read_text(encoding="utf-8")
        self.run_script({})
        self.assertEqual(self.page.read_text(encoding="utf-8"), once)

    def test_fails_on_markdown_outside_the_subset(self):
        lines = ["#### Deep heading", "1. Numbered", "A paragraph.", "- *italic*", "- _italic_",
                 "- [x](docs.md)", "- [x](http://example.com)", "- ~~old~~", "- <https://x.com>",
                 "- ![alt](https://x.com/a.png)", "- caf&eacute;", "- &#233;", "- \\*not bold\\*",
                 "### ", "- ", "### **Bold** heading", "### See [docs](https://x.com)", "### `code`",
                 "- Read https://example.com/docs.", "- www.example.com", "- someone@example.com",
                 "- ~tilde~ is struck", "- ** spaced ** is bold", "- **bold **",
                 "- [q](https://x.com/a?b=1&amp;c=2)", "- [x](https://x.com/a\\_b)",
                 "- [the \\[ key](https://x.com)"]
        for line in lines:
            with self.subTest(line=line):
                result = self.run_script({"v1.0.0.md": f"### Fixes\n{line}\n"})
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("v1.0.0.md:2", result.stderr)
                self.assertEqual(self.page.read_text(encoding="utf-8"), PAGE)


if __name__ == "__main__":
    unittest.main()
