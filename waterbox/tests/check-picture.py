#!/usr/bin/env python3
"""check-picture.py <picture.ppm> <reference.json> <renderer> [--record]

Is the picture the view it should be? The picture is cut into 8x5 cells and
each cell's average colour compared with the one recorded for that renderer in
the reference. A cell is wrong when its colour is more than TOLERANCE away (the
mean difference of red, green and blue, out of 255); the picture passes with at
most ALLOWED wrong cells. Averages let a driver's own rasterising and an idle
character's animation through, and catch a missing or wrong sky, wall, floor,
character or HUD. No picture of the game is kept in the repository.

--record writes the picture's cells into the reference as that renderer's: look
at the picture first.
"""
import json
import sys

COLS, ROWS, TOLERANCE, ALLOWED = 8, 5, 16, 1


def cells(path):
    with open(path, "rb") as f:
        _, size, _, px = f.read().split(b"\n", 3)
    w, h = map(int, size.split())
    out = []
    for r in range(ROWS):
        for c in range(COLS):
            total, n = [0, 0, 0], 0
            for y in range(r * h // ROWS, (r + 1) * h // ROWS):
                row = px[(y * w + c * w // COLS) * 3:(y * w + (c + 1) * w // COLS) * 3]
                for i in range(3):
                    total[i] += sum(row[i::3])
                n += len(row) // 3
            out.append([round(t / n) for t in total])
    return out


picture, reference, renderer = sys.argv[1:4]
got = cells(picture)
try:
    with open(reference) as f:
        ref = json.load(f)
except FileNotFoundError:
    ref = {}
if "--record" in sys.argv:
    ref[renderer] = got
    with open(reference, "w") as f:
        f.write("{\n" + ",\n".join(f" {json.dumps(k)}: {json.dumps(v)}" for k, v in sorted(ref.items())) + "\n}\n")
    sys.exit(0)
apart = [sum(abs(a - b) for a, b in zip(g, w)) / 3 for g, w in zip(got, ref[renderer])]
wrong = sum(1 for d in apart if d > TOLERANCE)
print(f"{wrong} of {len(apart)} cells wrong, the furthest {max(apart):.0f} of 255")
sys.exit(0 if wrong <= ALLOWED else 1)
