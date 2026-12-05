#!/usr/bin/env python3
"""check-properties.py - the gate's properties leg: the Game State domain, read
the way Chimera reads it - by the property table (GetGameProperties), never by
the struct - holds what the game did.

usage: check-properties.py <dump> <movie|timers|spindash|boss> [--swap NAME NAME]

<dump> is what a harness's --game-state wrote: every step's Game State block,
one after the other, and the property table beside it in <dump>.json.

  movie   waterbox/tests/gfz1-run.txt in Greenflower Zone Act 1: the player is
          in the level once the game state says so; Forward moves it and gives
          it speed, and thrust along the way it faces (none before), the
          total thrust the length of its X and Y;
          Jump lifts it; the Turn axis turns it (the angle changes
          only while it is held); speed is what the game reckons from the
          momentum (P_AproxDistance) whenever the player is in the air
  timers  the same with waterbox/tests/timers.lua loaded: from leveltime 20,
          speed shoes 200 and invincibility 150 counting down a tic at a time,
          air 1000 + leveltime and space 3000 + leveltime, and the conveyor and
          platform momenta 5000 + leveltime, -(5000 + leveltime) and
          7000 + leveltime
  spindash  waterbox/tests/spindash.txt in Greenflower Zone Act 1: Spin held
          from a standstill revs a spindash - charging from the character's
          Min Dash, 1.0 more a tic, never past Max Dash - and letting go
          launches the player at the charge, which goes back to 0
  boss    Greenflower Zone Act 1 with waterbox/tests/boss.lua loaded: no boss
          until leveltime 30, then an Egg Mobile at full health, not flashing;
          hit at 40, one health less and flashing, until its pain state ends,
          then not flashing at that health; Metal Sonic's dash mode counter
          2000 + leveltime from 20; the normal speed Sonic's (36)

--swap NAME NAME reads the two properties each where the table puts the
other: the leg's teeth (a table that misplaces two fields of the same type
inside the block does not pass - Player.Angle and Player.Speed or Player.Thrust X and Player.Thrust Y or Player.Thrust and
Player.Thrust X for the movie,
Timers.Air and Timers.Space for the timers).

Prints "ok ..." and exits 0, or the first thing wrong and exits 1.
"""
import json
import math
import struct
import sys

FORMATS = {"bool": "<?", "u8": "<B", "s8": "<b", "u16": "<H", "s16": "<h", "u32": "<I", "s32": "<i"}
WANT = ["Game.Tic", "Game.Level Time", "Game.State", "Game.Map", "Player.In Level",
        "Player.X", "Player.Y", "Player.Z", "Player.Floor Z", "Player.Ceiling Z", "Player.Momentum X", "Player.Momentum Y", "Player.Momentum Z",
        "Player.Thrust", "Player.Thrust X", "Player.Thrust Y", "Player.Angle", "Player.Speed",
        "Timers.Speed Shoes", "Timers.Invincibility", "Timers.Space", "Timers.Air",
        "Player.Conveyor Momentum X", "Player.Conveyor Momentum Y", "Player.Platform Momentum Z",
        "Player.Dash Speed", "Player.Min Dash", "Player.Max Dash", "Player.Flags", "Player.Charging Spindash",
        "Player.Dashmode", "Player.Normal Speed", "Boss.Active", "Boss.Health", "Boss.Max Health", "Boss.Flashing"]
SET_BY_TIMERS = ["Timers.Speed Shoes", "Timers.Invincibility", "Timers.Space", "Timers.Air",
                 "Player.Conveyor Momentum X", "Player.Conveyor Momentum Y", "Player.Platform Momentum Z"]
GS_LEVEL = 1


def fail(msg):
    print("FAIL " + msg)
    sys.exit(1)


def aprox_distance(dx, dy):
    # SRB2's P_AproxDistance: dx + dy - min(dx, dy) / 2, on 16.16 values
    dx, dy = abs(dx), abs(dy)
    return dx + dy - (min(dx, dy) >> 1)


def main():
    args = sys.argv[1:]
    swap = None
    if "--swap" in args:
        i = args.index("--swap")
        swap = args[i + 1:i + 3]
        del args[i:i + 3]
    if len(args) != 2 or args[1] not in ("movie", "timers", "spindash", "boss"):
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    dump, mode = args

    table = json.load(open(dump + ".json"))
    props = table["properties"]
    if swap:
        a, b = (next(p for p in props if p["name"] == n) for n in swap)
        a["offset"], b["offset"] = b["offset"], a["offset"]
    # the Objects and Level areas have their own test (check-world.py)
    props = [p for p in props if p.get("domain") not in ("Objects", "Level")]
    names = [p["name"] for p in props]
    if names != WANT:
        fail(f"the table's names are {names}, not {WANT}")
    size = max(p["offset"] + struct.calcsize(FORMATS[p["type"]]) for p in props)
    for p in props:
        if p.get("domain") != "Game State" or p.get("writable", True) is not False:
            fail(f"{p['name']}: not a read-only Game State property")

    data = open(dump, "rb").read()
    # the block's size: the dump is whole steps of it, at least as large as
    # the table reaches (128 bytes now; the table may not run past it)
    block = 128
    if len(data) % block or size > block:
        fail(f"the dump ({len(data)} bytes) is not whole {block}-byte blocks, or the table reaches {size}")
    steps = []
    for k in range(len(data) // block):
        b = data[k * block:(k + 1) * block]
        v = {}
        for p in props:
            off = p["offset"]
            fmt = FORMATS[p["type"]]
            if off < 0 or off + struct.calcsize(fmt) > block:
                fail(f"{p['name']} read at {off}, outside the block")
            x = struct.unpack_from(fmt, b, off)[0]
            if "bit" in p:
                x = (x >> p["bit"]) & ((1 << p["bits"]) - 1)
            v[p["name"]] = x
        steps.append(v)

    level = [(i + 1, v) for i, v in enumerate(steps) if v["Game.State"] == GS_LEVEL and v["Player.In Level"]]
    if not level:
        fail("the player is never in the level")
    for n, v in enumerate(steps, 1):
        if v["Player.In Level"] and v["Game.State"] != GS_LEVEL:
            fail(f"step {n}: in a level, the game state says {v['Game.State']}")
        if v["Game.Map"] != 1 and v["Game.State"] == GS_LEVEL:
            fail(f"step {n}: map {v['Game.Map']}, not Greenflower Zone Act 1")

    if mode == "movie":
        # steps of the movie (waterbox/tests/gfz1-run.txt): Forward 80-260,
        # Jump 120-130, Turn 180-220
        at = dict(level)
        before, after = at[79], at[170]
        moved = abs(after["Player.X"] - before["Player.X"]) + abs(after["Player.Y"] - before["Player.Y"])
        if moved < 200 * 65536:
            fail(f"Forward from step 80 to 170 moved the player {moved / 65536:.2f} units")
        if max(at[s]["Player.Speed"] for s in range(100, 170)) < 20 * 65536:
            fail("no speed while running")
        if max(at[s]["Player.Z"] for s in range(121, 160)) <= before["Player.Z"] + 32 * 65536:
            fail("the jump did not lift the player")
        if max(at[s]["Player.Momentum Z"] for s in range(121, 135)) <= 0:
            fail("no upward momentum after Jump")
        turned = {at[s]["Player.Angle"] for s in range(182, 221)}
        if len(turned) < 10:
            fail(f"the Turn axis held: {len(turned)} angles")
        if len({at[s]["Player.Angle"] for s in range(140, 180)}) != 1 or len({at[s]["Player.Angle"] for s in range(225, len(steps) + 1)}) != 1:
            fail("the angle changed with no Turn held")
        # thrust: none before Forward is held; while it is, a push along the
        # way the player faces (Forward alone, no strafing), through the turn
        # too (the run starts at 45 degrees, where X and Y are the same)
        if any(at[s]["Player.Thrust"] or at[s]["Player.Thrust X"] or at[s]["Player.Thrust Y"] for s in at if s < 80):
            fail("thrust before Forward was held")
        pushed = 0
        for s in range(82, 260):
            v = at[s]
            tx, ty = v["Player.Thrust X"], v["Player.Thrust Y"]
            # the total: the length of the two (R_PointToDist2's, from its
            # angle tables: within a few units of 1/65536 of the exact length)
            length = math.hypot(tx, ty)
            if abs(v["Player.Thrust"] - length) > 16 + length / 1000:
                fail(f"step {s}: thrust {v['Player.Thrust']}, the length of ({tx}, {ty}) is {length:.0f}")
            if not tx and not ty:
                continue
            pushed += 1
            facing = v["Player.Angle"] * 2 * math.pi / 2 ** 32
            off = (math.atan2(ty, tx) - facing + math.pi) % (2 * math.pi) - math.pi
            if abs(off) > math.radians(2):
                fail(f"step {s}: thrust ({tx}, {ty}) points {math.degrees(off):.1f} degrees off the player's facing")
        if pushed < 100:
            fail(f"only {pushed} steps with thrust while Forward is held")
        airborne = 0
        for s in range(122, 160):
            v = at[s]
            # in the air speed is the momentum's (no floor to be relative to)
            if v["Player.Momentum Z"] != 0:
                airborne += 1
                want = aprox_distance(v["Player.Momentum X"], v["Player.Momentum Y"])
                if abs(v["Player.Speed"] - want) > 2:
                    fail(f"step {s}: speed {v['Player.Speed']}, the momentum's {want}")
        if airborne < 10:
            fail(f"only {airborne} airborne steps to compare speed with momentum")
        # nothing collected, no conveyor and no moving floor on the movie's path
        for name in SET_BY_TIMERS + ["Player.Dash Speed", "Player.Charging Spindash", "Player.Dashmode",
                                     "Boss.Active", "Boss.Health", "Boss.Max Health", "Boss.Flashing"]:
            if any(v[name] for v in steps):
                fail(f"{name} is not 0 on the movie's path")
        print(f"ok movie: {len(level)} steps in the level; moved {moved / 65536:.0f} units, thrust along the facing on {pushed} steps, jumped, "
              f"{len(turned)} angles while turning, speed the momentum's on {airborne} airborne steps")
    elif mode == "spindash":
        charging = [s for s, v in level if v["Player.Charging Spindash"]]
        if len(charging) < 30 or charging != list(range(charging[0], charging[-1] + 1)):
            fail(f"Spin held from a standstill: charging on steps {charging[:3]}..{charging[-3:]}, not one run of 30 or more")
        at = dict(level)
        least, most = at[charging[0]]["Player.Min Dash"], at[charging[0]]["Player.Max Dash"]
        if not 0 < least < most:
            fail(f"Min Dash {least}, Max Dash {most}")
        if at[charging[0]]["Player.Dash Speed"] != least:
            fail(f"the charge starts at {at[charging[0]]['Player.Dash Speed']}, not Min Dash {least}")
        for s in charging[1:]:
            d, before = at[s]["Player.Dash Speed"], at[s - 1]["Player.Dash Speed"]
            if not (d == min(before + 65536, most) or (s == charging[-1] and d == before)):
                fail(f"step {s}: charge {d / 65536}, after {before / 65536}")
            if d > most:
                fail(f"step {s}: charge {d / 65536} past Max Dash")
        launched = at[charging[-1] + 1]
        last = at[charging[-1]]["Player.Dash Speed"]
        if launched["Player.Dash Speed"] != 0 or launched["Player.Speed"] != last:
            fail(f"let go: charge {launched['Player.Dash Speed']}, speed {launched['Player.Speed'] / 65536}, not 0 and {last / 65536}")
        if any(at[s]["Player.Dash Speed"] for s in at if s < charging[0]):
            fail("a charge before Spin was held")
        revs = (last - least) // 65536
        print(f"ok spindash: charged {least / 65536:.0f} to {last / 65536:.0f} ({revs} revs of {(most - least) // 65536}) "
              f"over {len(charging)} steps, launched at {last / 65536:.0f}")
    elif mode == "boss":
        flash_end = None
        for s, v in level:
            lt = v["Game.Level Time"]
            where = f"step {s} (leveltime {lt})"
            if v["Player.Normal Speed"] != 36 * 65536:
                fail(f"{where}: normal speed {v['Player.Normal Speed'] / 65536}, not Sonic's 36")
            if lt >= 20 and v["Player.Dashmode"] != 2000 + lt:
                fail(f"{where}: dash mode {v['Player.Dashmode']}, boss.lua set {2000 + lt}")
            active, health, most, flashing = (v["Boss.Active"], v["Boss.Health"], v["Boss.Max Health"], v["Boss.Flashing"])
            if lt < 30:
                if active or health or most or flashing:
                    fail(f"{where}: a boss before boss.lua spawned one")
                continue
            if not active or most <= 1:
                fail(f"{where}: active {active}, max health {most}")
            if lt < 40:
                if health != most or flashing:
                    fail(f"{where}: health {health}/{most}, flashing {flashing} before the hit")
                continue
            if health != most - 1:
                fail(f"{where}: health {health}/{most} after one hit")
            if lt == 40 and not flashing:
                fail(f"{where}: not flashing when hit")
            if flash_end is None and not flashing:
                flash_end = lt
            if flash_end is not None and flashing:
                fail(f"{where}: flashing again at {lt}, after it stopped at {flash_end}")
        if flash_end is None:
            fail("the boss never stopped flashing")
        print(f"ok boss: none until leveltime 30, then {most}/{most}; hit at 40: {most - 1}/{most}, flashing until {flash_end}; "
              f"dash mode as boss.lua set it; normal speed 36")
    else:
        seen = 0
        for s, v in level:
            lt = v["Game.Level Time"]
            if lt < 20:
                continue
            seen += 1
            want = {"Timers.Speed Shoes": max(0, 200 - (lt - 20)), "Timers.Invincibility": max(0, 150 - (lt - 20)),
                    "Timers.Air": 1000 + lt, "Timers.Space": 3000 + lt,
                    "Player.Conveyor Momentum X": 5000 + lt, "Player.Conveyor Momentum Y": -(5000 + lt),
                    "Player.Platform Momentum Z": 7000 + lt}
            for name, w in want.items():
                if v[name] != w:
                    fail(f"step {s} (leveltime {lt}): {name} {v[name]}, timers.lua set {w}")
        if seen < 150:
            fail(f"only {seen} steps from leveltime 20")
        print(f"ok timers: speed shoes, invincibility, air, space and the conveyor and platform momenta as timers.lua set them, {seen} steps")


main()
