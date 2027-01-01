#!/usr/bin/env python3
"""Keep a markdown body's blocks apart once jira-cli has turned it into Jira's wiki text.

jira-cli drops the break between a plain paragraph and a heading, list, or quote after it
("Done when:* A replay"), and reads a list with no blank line above it as text.

  jira_text.py spaced FILE    print FILE with a blank line above each such list
  jira_text.py split FILE     read the stored wiki text on stdin, print it with each joined block split
  jira_text.py check FILE     read the stored wiki text on stdin; exit 1, naming what differs, unless it holds FILE's blocks
"""

import re
import sys
from pathlib import Path

ITEM = re.compile(r"\s*(?:[-*+]|\d+[.)])\s+(?=\S)")
HEADING = re.compile(r"#{1,6}\s+(?=\S)")
QUOTE = re.compile(r">\s?")
FENCE = re.compile(r"\s*(```|~~~)")


def kind(line):
    for name, pattern in (("heading", HEADING), ("item", ITEM), ("quote", QUOTE)):
        if pattern.match(line):
            return name, line[pattern.match(line).end() :]
    return "text", line


def blocks(source):
    """Each line outside a code fence as (kind, text, line above it is blank)."""
    fenced, blank = False, True
    for line in source.splitlines():
        if FENCE.match(line):
            fenced, blank = not fenced, False
            yield "fence", line, False
        elif fenced:
            yield "fence", line, False
        elif not line.strip():
            blank = True
            yield "blank", line, False
        else:
            yield *kind(line), blank
            blank = False


def spaced(source):
    out, above = [], None
    for line, (name, _, blank) in zip(source.splitlines(), blocks(source)):
        # text right under a list item continues the item, so a list after it needs no blank line
        name = "item" if name == "text" and above == "item" and not blank else name
        if name == "item" and above == "text" and not blank and ITEM.match(line):
            out.append("")
        above = name
        out.append(line)
    return "\n".join(out) + "\n"


def joins(source):
    """(last word of a paragraph, first word of the block after it) for each place jira-cli can join."""
    above = None
    for name, text, _ in blocks(source):
        if name == "blank":
            continue
        words = re.findall(r"\w+", text)
        if name in ("heading", "item", "quote") and above and words:
            yield above, words[0]
        above = words[-1] if name == "text" and words else None


def split(source, wiki):
    for last, first in joins(source):
        joined = rf"(\b{re.escape(last)}[^\w\n]*?)((?:h[1-6]\. |[*#]+ |\{{quote\}})[^\w]*{re.escape(first)}\b)"
        wiki = re.sub(joined, r"\1\n\n\2", wiki, count=1)
    return wiki


def differs(source, wiki):
    wiki = re.sub(r"^\{(code|noformat)[^}]*\}$.*?^\{\1\}$", "", wiki.replace("\r", ""), flags=re.S | re.M)
    names = [name for name, _, _ in blocks(source)]
    found = {"heading": len(re.findall(r"^h[1-6]\. ", wiki, re.M)), "item": len(re.findall(r"^[*#-]+ ", wiki, re.M))}
    return [f"{names.count(n)} {n}s written, {found[n]} stored" for n in found if names.count(n) != found[n]]


if __name__ == "__main__":
    verb, body = sys.argv[1], Path(sys.argv[2]).read_text().replace("\r\n", "\n")
    if verb == "spaced":
        sys.stdout.write(spaced(body))
    elif verb == "split":
        sys.stdout.write(split(body, sys.stdin.read()))
    elif wrong := differs(body, sys.stdin.read()):
        sys.exit("; ".join(wrong))
