#!/usr/bin/env python3
"""Run the SimpleEnglish linter on the msgids of a gettext template.

Each msgid (and msgid_plural) is linted as one procedural sentence, so the
hits point at the msgid, not at a line of the .pot. Placeholders ({0}) count
as one word. The report is a warning: the exit status is always 0.

Usage: lint_pot.py FILE.pot
See docs/contributing/diagnostic-messages.md, section 8.
"""
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import ste_lint  # noqa: E402  (vendored, MIT, AminBlg/SimpleEnglish @ 32ea2d3)

KEYWORD = re.compile(r'^(msgctxt|msgid|msgid_plural|msgstr(\[\d+\])?)\s+"(.*)"\s*$')
CONTINUATION = re.compile(r'^"(.*)"\s*$')
PLACEHOLDER = re.compile(r"\{\d+\}")


def unescape(text):
    return text.replace('\\"', '"').replace("\\n", "\n").replace("\\\\", "\\")


def entries(path):
    """Return (msgctxt, msgid text) for every msgid and msgid_plural."""
    ctxt, key, value = None, None, None
    out = []

    def flush():
        if key in ("msgid", "msgid_plural") and value:
            out.append((ctxt, unescape(value)))

    for line in path.read_text(encoding="utf-8").splitlines():
        m = KEYWORD.match(line)
        if m:
            flush()
            key, value = m.group(1), m.group(3)
            if key == "msgctxt":
                ctxt = value
            continue
        m = CONTINUATION.match(line)
        if m and key:
            value += m.group(1)
            continue
        if not line.strip():
            flush()
            ctxt, key, value = None, None, None
    flush()
    return out


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: lint_pot.py FILE.pot")
    path = pathlib.Path(sys.argv[1])
    total = 0
    for ctxt, msgid in entries(path):
        sentence = PLACEHOLDER.sub("X", msgid).rstrip() + "."
        for hit in ste_lint.lint_detail(sentence, "procedural"):
            total += 1
            print(f"warning: [{ctxt or '-'}] {msgid!r}: {hit['category']}: {hit['text']}")
    print(f"{total} SimpleEnglish warning(s) in {path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
