"""Writes the release list in site/whats-new.html from docs/releases/v<version>.md.

Only notes whose tag v<version> exists are listed, so the site never announces a version people
can't install. The notes use the Markdown subset the app's What's New window reads: `### `
headings and `- ` bullets, with inline bold, code and links. Anything else stops the run, naming
the file and line, because it would also render wrong in the app.

Usage: python3 -I scripts/whats_new.py [notes folder] [page]
"""

import datetime
import html
import itertools
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
RELEASES = "https://github.com/marksamuelku/slashie/releases/tag/"
LIST = re.compile(r'(<div class="prose">\n).*?(\n    </div>\n  </main>)', re.S)
INLINE = re.compile(r"`([^`]+)`|\*\*(.+?)\*\*|\[([^\]]+)\]\((https://[^)\s]+)\)")


class NotesError(Exception):
    pass


def inline(text, where):
    out, end = [], 0
    for m in INLINE.finditer(text):
        out.append(plain(text[end : m.start()], where))
        code, bold, label, url = m.groups()
        if code is not None:
            out.append(f"<code>{html.escape(code, quote=False)}</code>")
        elif bold is not None:
            out.append(f"<strong>{inline(bold, where)}</strong>")
        else:
            out.append(f'<a href="{html.escape(url)}">{inline(label, where)}</a>')
        end = m.end()
    out.append(plain(text[end:], where))
    return "".join(out)


def plain(text, where):
    # Left over from inline Markdown the subset doesn't have (italics, a link to a relative path),
    # which the app would render and the site would show as raw marks.
    if m := re.search(r"[*`\[\]]", text):
        raise NotesError(f"{where}: unsupported Markdown {m.group()!r}")
    return html.escape(text, quote=False)


def entry(path, date):
    tag = path.stem
    lines = path.read_text(encoding="utf-8").splitlines()
    numbered = [(f"{path}:{n}", line) for n, line in enumerate(lines, 1) if line.strip()]
    blocks = []
    for is_bullet, group in itertools.groupby(numbered, lambda item: item[1].startswith("- ")):
        if is_bullet:
            items = [f"          <li>{inline(line[2:].strip(), where)}</li>" for where, line in group]
            blocks.append("        <ul>\n" + "\n".join(items) + "\n        </ul>")
            continue
        for where, line in group:
            if not line.startswith("### "):
                raise NotesError(f"{where}: only ### headings and - bullets are supported: {line}")
            blocks.append(f"        <h3>{inline(line[4:].strip(), where)}</h3>")
    day = datetime.date.fromisoformat(date)
    return (
        f'      <article class="release" aria-labelledby="{tag}">\n'
        f'        <div class="release-head"><h2 id="{tag}">{tag}</h2>'
        f"<span>{day.day} {day:%B %Y}</span>"
        f'<a href="{RELEASES}{tag}">On GitHub</a></div>\n'
        + "\n".join(blocks)
        + "\n      </article>"
    )


def generate(notes, page):
    # creatordate is the tagger's date, or the tagged commit's for a lightweight tag.
    refs = subprocess.run(
        ["git", "for-each-ref", "--format=%(refname:short) %(creatordate:short)", "refs/tags/v*"],
        cwd=notes, capture_output=True, text=True, check=True,
    ).stdout
    dates = dict(line.split() for line in refs.splitlines())
    released = [p for p in notes.glob("v*.md") if p.stem in dates]
    released.sort(key=lambda p: tuple(int(n) for n in p.stem[1:].split(".")), reverse=True)
    entries = "\n\n".join(entry(p, dates[p.stem]) for p in released)
    text, count = LIST.subn(lambda m: m[1] + entries + m[2], page.read_text(encoding="utf-8"))
    if count != 1:
        raise NotesError(f"{page}: no release list to replace")
    page.write_text(text, encoding="utf-8")


if __name__ == "__main__":
    args = [pathlib.Path(a) for a in sys.argv[1:]]
    notes = args[0] if args else ROOT / "docs/releases"
    page = args[1] if len(args) > 1 else ROOT / "site/whats-new.html"
    try:
        generate(notes, page)
    except NotesError as error:
        sys.exit(f"error: {error}")
