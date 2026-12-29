#!/usr/bin/env python3
"""
Remove platform-specific network objects from an extracted UCS.

An rSeries (F5OS) tenant does not own physical ports or trunks, so a UCS from
an iSeries / older platform must not contain them when loaded with
`platform-migrate`. This script edits <ucs_dir>/config/bigip_base.conf and
removes:

  * top-level   net trunk <name> { ... }
  * top-level   net interface <name> { ... }
  * inside every net vlan / net stp object: interfaces { ... } and trunks { ... }
  * empty interfaces { } / trunks { } blocks left behind

VLAN names, tags and everything else are left untouched.

Usage:
    python3 ucs_strip_platform_config.py <extracted_ucs_dir> [--dry-run]
"""
import argparse
import os
import re
import sys


def end_of_block(s, i):
    """Return the index just after the block whose first '{' is at/after i.

    Braces inside double-quoted strings are ignored.
    """
    start = s.index("{", i)
    depth = 0
    in_quote = False
    k = start
    while k < len(s):
        c = s[k]
        if in_quote:
            if c == "\\":
                k += 1
            elif c == '"':
                in_quote = False
        else:
            if c == '"':
                in_quote = True
            elif c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
                if depth == 0:
                    return k + 1
        k += 1
    raise ValueError("unbalanced braces")


def count_braces(s):
    """Quote-aware count of (opening, closing) braces."""
    opened = closed = 0
    in_quote = False
    k = 0
    while k < len(s):
        c = s[k]
        if in_quote:
            if c == "\\":
                k += 1
            elif c == '"':
                in_quote = False
        else:
            if c == '"':
                in_quote = True
            elif c == "{":
                opened += 1
            elif c == "}":
                closed += 1
        k += 1
    return opened, closed


def remove_top_level(s, pattern):
    """Delete every top-level block whose header line matches pattern."""
    header = re.compile(pattern, re.M)
    removed = 0
    while True:
        m = header.search(s)
        if not m:
            break
        end = end_of_block(s, m.start())
        s = s[:m.start()] + s[end:].lstrip("\n")
        removed += 1
    return s, removed


def strip_inner(s, header_pattern, inner_names):
    """Inside each object matching header_pattern, delete inner_names blocks."""
    header = re.compile(header_pattern, re.M)
    inner = re.compile(r"^[ \t]+(?:%s) \{" % "|".join(inner_names), re.M)
    removed = 0
    pos = 0
    while True:
        m = header.search(s, pos)
        if not m:
            break
        end = end_of_block(s, m.start())
        block = s[m.start():end]
        im = inner.search(block)
        while im:
            ie = end_of_block(block, im.start())
            block = block[:im.start()] + block[ie:].lstrip("\n")
            removed += 1
            im = inner.search(block)
        s = s[:m.start()] + block + s[end:]
        pos = m.start() + len(block)
    return s, removed


def strip_conf(s):
    """Apply all removals. Returns (new_text, summary_dict)."""
    summary = {}
    s, summary["net trunk"] = remove_top_level(s, r"^net trunk [^\n]*\{")
    s, summary["net interface"] = remove_top_level(s, r"^net interface [^\n]*\{")
    s, summary["net vlan interfaces/trunks"] = strip_inner(
        s, r"^net vlan [^\n]*\{", ["interfaces", "trunks"])
    s, summary["net stp interfaces/trunks"] = strip_inner(
        s, r"^net stp [^\n]*\{", ["interfaces", "trunks"])
    s, n_empty = re.subn(r"^[ \t]+(?:trunks|interfaces) \{\s*\}\n", "", s, flags=re.M)
    summary["empty blocks"] = n_empty
    return s, summary


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("ucs_dir", help="directory where the UCS was extracted (contains config/)")
    ap.add_argument("--dry-run", action="store_true", help="show what would be removed, change nothing")
    args = ap.parse_args()

    path = os.path.join(args.ucs_dir, "config", "bigip_base.conf")
    if not os.path.isfile(path):
        sys.exit("ERROR: %s not found" % path)

    with open(path) as fh:
        original = fh.read()

    before = count_braces(original)
    if before[0] != before[1]:
        sys.exit("ERROR: input file already has unbalanced braces %s" % (before,))

    try:
        new, summary = strip_conf(original)
    except ValueError as exc:
        sys.exit("ERROR: %s, file left unchanged" % exc)

    after = count_braces(new)
    if after[0] != after[1]:
        sys.exit("ERROR: braces unbalanced after edit %s, file left unchanged" % (after,))

    for key, val in summary.items():
        print("%-28s removed: %d" % (key, val))
    print("braces: %d %d" % after)

    left = re.findall(r"^net trunk|^\s+[0-9]+\.[0-9]+ \{|^\s+(?:trunks|interfaces) \{", new, re.M)
    if left:
        print("WARNING: %d leftover reference(s), check the file manually" % len(left))

    if args.dry_run:
        print("dry run: no changes written")
        return
    with open(path, "w") as fh:
        fh.write(new)
    print("written: %s" % path)


if __name__ == "__main__":
    main()
