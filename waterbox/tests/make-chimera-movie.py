#!/usr/bin/env python3
"""Turn one of this folder's movies into a movie Chimera plays.

usage: make-chimera-movie.py <waterbox.config> <movie.txt> <frames>

The test movies here are written by control name ("80-260: Forward",
"180-220: Turn=600"). Chimera's movie is one line per frame, "|" then each
analog axis as five characters and a comma, then one letter per button
(waterbox.config's mnemonics, a dot for a button not held), then "|". The
axes and buttons are in the order waterbox.config declares them. The movie is
written to standard output, <frames> lines long.
"""
import json
import re
import sys


def find(node, key):
    if isinstance(node, dict):
        if key in node:
            return node[key]
        for v in node.values():
            r = find(v, key)
            if r is not None:
                return r
    elif isinstance(node, list):
        for v in node:
            r = find(v, key)
            if r is not None:
                return r
    return None


def main():
    config, movie, count = sys.argv[1], sys.argv[2], int(sys.argv[3])
    cfg = json.load(open(config))
    buttons, letters, axes = find(cfg, "buttons"), find(cfg, "mnemonics"), find(cfg, "axes")
    frames = [dict() for _ in range(count)]
    for line in open(movie):
        m = re.match(r"(\d+)(?:-(\d+))?:\s*(.*)", line.split("#")[0].strip())
        if not m:
            continue
        first, last = int(m[1]), int(m[2] or m[1])
        for item in m[3].split(","):
            name, _, value = item.strip().partition("=")
            for f in range(first, min(last, count - 1) + 1):
                frames[f][name.strip()] = int(value) if value else 1
    for f in frames:
        axis_text = "".join("%5d," % f.get(a["name"], 0) for a in axes)
        button_text = "".join(letters[b] if f.get(b) else "." for b in buttons)
        print("|" + axis_text + button_text + "|")


main()
