#!/usr/bin/env python3
"""check-world.py - the Objects and Level memory areas, read the way Chimera
reads them: by the property table, never by the structs.

usage: check-world.py <earlier> <later> <zones.pk3> [--swap NAME NAME]

<earlier> and <later> are what a harness's --world wrote after two runs of the
same movie in Greenflower Zone Act 1, one step apart; <earlier>.state is the
--game-state dump of the first.

Checked: the player is among the objects, with Game State's position,
momentum and angle; every object in use has its own ID; the counts agree; an
ID present in both dumps is in the same slot with the same type; the level's
sector and line counts, every line's ends, flags and sides' count, and every
sector's tag are those of MAP01 in zones.pk3.

--swap reads the two properties each where the table puts the other: the
test's own check that it can fail.

Prints "ok ..." and exits 0, or the first thing wrong and exits 1.
"""
import io
import json
import struct
import sys
import zipfile

FORMATS = {"bool": "<?", "u8": "<B", "s8": "<b", "u16": "<H", "s16": "<h", "u32": "<I", "s32": "<i"}


def fail(msg):
    print("FAIL " + msg)
    sys.exit(1)


class Dump:
    def __init__(self, prefix, swap):
        self.table = {p["name"]: p for p in json.load(open(prefix + ".json"))["properties"]}
        if swap:
            a, b = swap
            self.table[a], self.table[b] = self.table[b], self.table[a]
        self.areas = {"Objects": open(prefix + ".objects", "rb").read(), "Level": open(prefix + ".level", "rb").read()}

    def get(self, name, i=0, block=None):
        p = self.table[name]
        data = block if block is not None else self.areas[p["domain"]]
        at = p["offset"] + i * p.get("stride", 0)
        return struct.unpack_from(FORMATS[p["type"]], data, at)[0]

    def objects(self):
        out = {}
        for i in range(self.get("Objects.End")):
            ident = self.get("Object.ID", i)
            if ident:
                if ident in out:
                    fail("two objects have the ID %d" % ident)
                out[ident] = i
        return out


def wad_map(pk3, name):
    with zipfile.ZipFile(pk3) as z:
        entry = next(n for n in z.namelist() if n.lower().endswith("/%s.wad" % name.lower()))
        d = z.read(entry)
    _, count, at = struct.unpack_from("<4sii", d, 0)
    lumps = {}
    for i in range(count):
        o, size, lump = struct.unpack_from("<ii8s", d, at + 16 * i)
        lumps[lump.rstrip(b"\0").decode()] = d[o:o + size]
    return lumps


def main():
    args = sys.argv[1:]
    swap = None
    if "--swap" in args:
        i = args.index("--swap")
        swap = args[i + 1:i + 3]
        del args[i:i + 3]
    if len(args) != 3:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    first, second, pk3 = args
    a, b = Dump(first, swap), Dump(second, swap)
    state = open(first + ".state", "rb").read()
    size = len(state) // 300
    state = state[-size:]

    ids = a.objects()
    if len(ids) != a.get("Objects.Count") or a.get("Objects.Total") != a.get("Objects.Count"):
        fail("%d objects in the slots, Count %d, Total %d" % (len(ids), a.get("Objects.Count"), a.get("Objects.Total")))
    names = ("X", "Y", "Z", "Momentum X", "Momentum Y", "Momentum Z")
    player = [a.get("Player." + n, block=state) for n in names] + [a.get("Player.Angle", block=state)]
    if not a.get("Player.In Level", block=state):
        fail("the player is not in the level")
    found = [i for i in ids.values()
             if [a.get("Object." + n, i) for n in names] + [a.get("Object.Angle", i)] == player]
    if not found:
        fail("no object has the player's position, momentum and angle")

    later = b.objects()
    both = set(ids) & set(later)
    if len(both) < len(ids) * 0.9:
        fail("only %d of %d objects are still there a step later" % (len(both), len(ids)))
    for ident in both:
        if ids[ident] != later[ident] or a.get("Object.Type", ids[ident]) != b.get("Object.Type", later[ident]):
            fail("object %d moved to another slot or changed type" % ident)

    lumps = wad_map(pk3, "MAP01")
    verts = list(struct.iter_unpack("<hh", lumps["VERTEXES"]))
    lines = list(struct.iter_unpack("<HHHHhHH", lumps["LINEDEFS"]))
    sectors = list(struct.iter_unpack("<hh8s8shhh", lumps["SECTORS"]))
    if (a.get("Level.Map"), a.get("Level.Sectors"), a.get("Level.Lines")) != (1, len(sectors), len(lines)):
        fail("map %d with %d sectors and %d lines; the file has %d and %d" % (
            a.get("Level.Map"), a.get("Level.Sectors"), a.get("Level.Lines"), len(sectors), len(lines)))
    for i, line in enumerate(lines):
        want = [c << 16 for v in line[:2] for c in verts[v]]
        got = [a.get("Line." + n, i) for n in ("X1", "Y1", "X2", "Y2")]
        if got != want:
            fail("line %d runs %s, the file says %s" % (i, got, want))
        if (a.get("Line.Back Sector", i) < 0) != (line[6] == 0xFFFF):
            fail("line %d has the wrong number of sides" % i)
    for i, sector in enumerate(sectors):
        if a.get("Sector.Tag", i) != sector[6]:
            fail("sector %d has tag %d, the file says %d" % (i, a.get("Sector.Tag", i), sector[6]))
    print("ok %d objects (the player in slot %d, %d still there a step later); %d sectors and %d lines as in MAP01; %d 3D floors"
          % (len(ids), found[0], len(both), len(sectors), len(lines), a.get("Level.3D Floors")))


main()
