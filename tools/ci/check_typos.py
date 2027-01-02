#!/usr/bin/env python3
"""Looks for two typos that DM compiles without a warning.

    python tools/ci/check_typos.py            check all the code
    python tools/ci/check_typos.py FILE...    check these files

negated-comparison: !x == y means (!x) == y, so it compares 0 or 1 with y. The same goes for !=, <, <=, > and >=.
    Write x != y. Comparing two negated values, as in !x != !y, is fine.
unindented-spawn: after spawn(10) with no code indented under it, only the next statement (with its block) waits. It
    looks like everything after it waits, or like nothing does. Indent what has to wait, or take the spawn out.

CI (.github/workflows/ci.yml) runs it on all the code. It fails if it finds any.
"""
import os
import re
import sys
from pathlib import Path

from check_security import without_comments

ROOT = Path(__file__).resolve().parents[2]
FOLDERS = ("__DEFINES", "code", "goon", "interface", "maps")

RULES = {
    "negated-comparison": "This compares the negated value, 0 or 1. Write x != y, not !x == y.",
    "unindented-spawn": "Only the next statement waits for this spawn. Indent everything that has to wait under it.",
}

NOT = re.compile(r"(?<![!\w])!(?![!=])\s*")
NAME = re.compile(r"(?:::|\?[.:]|[.:])?\s*(?:\.\.|[A-Za-z_]\w*|\d+(?:\.\d+)?)")
COMPARISON = re.compile(r"[ \t]*(?:==|!=|<=|>=|<(?!<)|>(?!>))\s*(!?)")
SPAWN = re.compile(r"(?<![\w/])spawn\b[ \t]*")  # Not a type path, like /obj/effect/spawn
PAIRS = {"(": ")", "[": "]"}


def after_brackets(code, start):
    """Where the bracket that opens at start ends, or None if it never does."""
    depth = 0
    for i in range(start, len(code)):
        if code[i] in "([":
            depth += 1
        elif code[i] in ")]":
            depth -= 1
            if not depth:
                return i + 1
    return None


def after_operand(code, start):
    """Where the value at start ends: a name or a bracket, with the vars, calls and indexes that follow it."""
    position = start
    while position < len(code):
        if code[position] in PAIRS:
            position = after_brackets(code, position)
            if position is None:
                return None
            continue
        if code.startswith("?[", position):
            position += 1
            continue
        name = NAME.match(code, position)
        if not name or (position > start and code[position] not in ".:?"):
            break
        position = name.end()
    return position if position > start else None


def indentation(line):
    return len(line) - len(line.lstrip())


def is_unindented_spawn(code, end):
    """Whether nothing follows the spawn that ends at end, on its line or indented under it."""
    rest, _, following = code[end:].partition("\n")
    if rest.strip(" \t;"):
        return False
    spawn_line = code[code.rfind("\n", 0, end) + 1:end]
    for line in following.split("\n"):
        if line.strip() and not line.lstrip().startswith("#"):
            return line.strip()[0] != "{" and indentation(line) <= indentation(spawn_line)
    return True


def find(text):
    """Yields (rule, line number) for everything in one file."""
    code = without_comments(text, keep_strings=False)
    for negation in NOT.finditer(code):
        end = after_operand(code, negation.end())
        comparison = end and COMPARISON.match(code, end)
        if comparison and not comparison.group(1):
            yield "negated-comparison", code.count("\n", 0, negation.start()) + 1
    for spawn in SPAWN.finditer(code):
        end = spawn.end()
        if code[end:end + 1] == "(":
            end = after_brackets(code, end)
        if end and is_unindented_spawn(code, end):
            yield "unindented-spawn", code.count("\n", 0, spawn.start()) + 1


def main():
    files = [Path(name) for name in sys.argv[1:]]
    if not files:
        files = [path for folder in FOLDERS for path in sorted((ROOT / folder).rglob("*.dm"))]
    found = 0
    for path in files:
        text = path.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
        name = path.relative_to(ROOT).as_posix() if path.is_absolute() else path.as_posix()
        for rule, number in find(text):
            found += 1
            if os.environ.get("GITHUB_ACTIONS"):
                print(f"::error file={name},line={number},title={rule}::{RULES[rule]}")
            else:
                print(f"{name}:{number}: {rule}: {RULES[rule]}")
    print(f"{found} typo{'' if found == 1 else 's'} found in {len(files)} files.")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
