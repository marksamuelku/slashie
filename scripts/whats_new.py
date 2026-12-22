"""Writes the release list in site/whats-new.html from docs/releases/v<version>.md, and the
disk image link in site/install.html.

Only notes whose tag v<version> exists are listed. A tag exists before its release does, so the
deploy also passes the published releases in --released, one `<tag> <YYYY-MM-DD>` line each: the
site never announces a version people can't install, and shows the day each was published. Without
--released the dates are the tags'. Every notes file is checked, listed or not, against the Markdown
subset the app's What's New window and the site both render the same: plain `### ` headings and
`- ` bullets, with inline bold, code and https links, and an image line under a bullet. Anything
else, or an image file that is missing or not a PNG, stops the run, naming the file and line, so a
bad file fails CI on its own pull request. The listed releases' image folders are copied to
releases/ beside the page, and the download link in install.html, also beside it, gets the newest
listed release's disk image.

Usage: python3 -I scripts/whats_new.py [notes folder] [page] [--released "<tag> <date>\\n..."]
"""

import argparse
import datetime
import html
import itertools
import os
import pathlib
import re
import shutil
import struct
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
RELEASES = "https://github.com/marksamuelku/slashie/releases/tag/"
DOWNLOADS = "https://github.com/marksamuelku/slashie/releases/download/"
DMG_LINK = re.compile(r'(<a class="btn" id="dmg" href=")[^"]*')
LIST = re.compile(r'(<div class="prose">\n).*?(\n    </div>\n  </main>)', re.S)
INLINE = re.compile(r"`([^`]+)`|\*\*(?=\S)(.+?)(?<=\S)\*\*|\[([^\[\]]+)\]\((https://(?:[^()\s]|\([^()\s]*\))+)\)")
# What the app renders and the site would show as raw marks: italics, strikethrough, a link that
# isn't https, an autolink, a bare address it links, an entity, a backslash escape. A lone [ or ],
# and a ~ that strikes nothing (~2 s, ~/Library), are text in both.
UNSUPPORTED = re.compile(
    r"[*`]|(?<!\w)_|_(?!\w)|~(?=\S)[^~]*(?<=\S)~|\]\(|<[A-Za-z][\w+.-]*:|https?://|www\.|[\w.+-]+@[\w-]+\.\w"
    r"|&#?\w+;|\\[!-/:-@\[-`{-~]"
)
VERSION = re.compile(r"v\d+\.\d+\.\d+")
IMAGE = re.compile(r"!\[([^\[\]]+)\]\(([^/()]+)/([a-z0-9-]+)\.png\)")


class NotesError(Exception):
    pass


def inline(text, where):
    out, end = [], 0
    for m in INLINE.finditer(text):
        out.append(plain(text[end : m.start()], where))
        code, bold, label, url = m.groups()
        if text[: m.start()].endswith("\\"):
            raise NotesError(f"{where}: unsupported escape before {m.group()}")
        if code is not None:
            out.append(f"<code>{html.escape(code, quote=False)}</code>")
        elif bold is not None:
            out.append(f"<strong>{inline(bold, where)}</strong>")
        elif text[: m.start()].endswith("!"):
            raise NotesError(f"{where}: unsupported Markdown image")
        elif re.search(r"&#?\w+;|\\", url):
            raise NotesError(f"{where}: unsupported entity or escape in {url}")
        else:
            out.append(f'<a href="{html.escape(url)}">{inline(label, where)}</a>')
        end = m.end()
    out.append(plain(text[end:], where))
    return "".join(out)


def plain(text, where):
    if m := UNSUPPORTED.search(text):
        raise NotesError(f"{where}: unsupported Markdown {m.group()!r}")
    return html.escape(text, quote=False)


def picture(line, path, where):
    m = IMAGE.fullmatch(line)
    if not m or not m[1].strip() or m[2] != path.stem:
        raise NotesError(f"{where}: an image line is ![<alt text>]({path.stem}/<name>.png), <name> in a-z, 0-9 and -: {line}")
    alt, tag, name = m.groups()
    plain(alt, where)
    folder = path.with_suffix("")
    # Listed: on a Mac a name in another case exists too, and the website then can't find it.
    files = os.listdir(folder) if folder.is_dir() else []
    sizes = []
    for file in (f"{name}.png", f"{name}-dark.png"):
        if file not in files:
            raise NotesError(f"{where}: missing image file {folder / file}")
        with open(folder / file, "rb") as png:
            header = png.read(24)
        if len(header) < 24 or not header.startswith(b"\x89PNG\r\n\x1a\n"):
            raise NotesError(f"{where}: {folder / file} is not a PNG")
        sizes.append(struct.unpack(">II", header[16:]))
    width, height = sizes[0]
    # Screenshots are 2x.
    return (
        f'<picture><source srcset="releases/{tag}/{name}-dark.png" media="(prefers-color-scheme: dark)">'
        f'<img src="releases/{tag}/{name}.png" alt="{html.escape(alt)}"'
        f' width="{width // 2}" height="{height // 2}" loading="lazy"></picture>'
    )


def entry(path):
    try:
        notes = path.read_text(encoding="utf-8")
    except UnicodeDecodeError:
        raise NotesError(f"{path}: not UTF-8") from None
    # The app reads the mark as text, so its first line is no heading or bullet there.
    if notes.startswith("\ufeff"):
        raise NotesError(f"{path}: starts with a byte order mark; save it as UTF-8 without one")
    lines = notes.splitlines()
    numbered = [(f"{path}:{n}", line) for n, line in enumerate(lines, 1) if line.strip()]
    blocks = []
    if not numbered:
        raise NotesError(f"{path}: empty notes")
    for is_list, group in itertools.groupby(numbered, lambda item: item[1].startswith(("- ", "!["))):
        if is_list:
            items = []
            for where, line in group:
                if line.startswith("- "):
                    items.append(inline(content(line, 2, where), where))
                elif items and not items[-1].endswith("</picture>"):
                    items[-1] += picture(line, path, where)
                else:
                    raise NotesError(f"{where}: an image goes right after its bullet, one per bullet: {line}")
            blocks.append("        <ul>\n" + "\n".join(f"          <li>{item}</li>" for item in items) + "\n        </ul>")
            continue
        for where, line in group:
            if not line.startswith("### "):
                raise NotesError(f"{where}: only ### headings and - bullets are supported: {line}")
            # The app shows a heading as plain text, inline marks included.
            blocks.append(f"        <h3>{plain(content(line, 4, where), where)}</h3>")
    return blocks


def content(line, marker, where):
    if not (rest := line[marker:].strip()):
        raise NotesError(f"{where}: nothing after {line.strip()!r}")
    return rest


def article(tag, date, blocks):
    day = datetime.date.fromisoformat(date)
    return (
        f'      <article class="release" aria-labelledby="{tag}">\n'
        f'        <div class="release-head"><h2 id="{tag}">{tag}</h2>'
        f"<span>{day.day} {day:%B %Y}</span>"
        f'<a href="{RELEASES}{tag}">On GitHub</a></div>\n'
        + "\n".join(blocks)
        + "\n      </article>"
    )


def generate(notes, page, published):
    if not notes.is_dir():
        raise NotesError(f"{notes}: no such folder")
    # creatordate is the tagger's date, or the tagged commit's for a lightweight tag.
    refs = subprocess.run(
        ["git", "for-each-ref", "--format=%(refname:short) %(creatordate:short)", "refs/tags/v*"],
        cwd=notes, capture_output=True, text=True,
    )
    if refs.returncode:
        raise NotesError(f"{notes}: can't read tags: {refs.stderr.strip()}")
    tagged = dict(line.split() for line in refs.stdout.splitlines())
    dates = tagged if published is None else dict(line.split() for line in published.splitlines())
    files = sorted(notes.glob("v*.md"))
    if bad := [p for p in files if not VERSION.fullmatch(p.stem)]:
        raise NotesError(f"{bad[0]}: name it v<major>.<minor>.<patch>.md, as release tags are")
    checked = {p.stem: entry(p) for p in files}
    released = sorted(
        (tag for tag in checked if tag in tagged and tag in dates),
        key=lambda tag: tuple(int(n) for n in tag[1:].split(".")),
        reverse=True,
    )
    entries = "\n\n".join(article(tag, dates[tag], checked[tag]) for tag in released)
    text, count = LIST.subn(lambda m: m[1] + entries + m[2], page.read_text(encoding="utf-8"))
    if count != 1:
        raise NotesError(f"{page}: no release list to replace")
    page.write_text(text, encoding="utf-8")
    if released:
        install = page.with_name("install.html")
        dmg = f"{DOWNLOADS}{released[0]}/Slashie-{released[0][1:]}.dmg"
        text, count = DMG_LINK.subn(lambda m: m[1] + dmg, install.read_text(encoding="utf-8"))
        if count != 1:
            raise NotesError(f"{install}: no download link to fill")
        install.write_text(text, encoding="utf-8")
    for tag in released:
        if (notes / tag).is_dir():
            shutil.copytree(notes / tag, page.parent / "releases" / tag, dirs_exist_ok=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("notes", nargs="?", type=pathlib.Path, default=ROOT / "docs/releases")
    parser.add_argument("page", nargs="?", type=pathlib.Path, default=ROOT / "site/whats-new.html")
    parser.add_argument("--released")
    args = parser.parse_args()
    try:
        generate(args.notes, args.page, args.released)
    except (NotesError, OSError) as error:
        sys.exit(f"error: {error}")
