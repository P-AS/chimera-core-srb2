#!/bin/sh
# run-gate.sh - the gate: every leg says what it compared.
#
# usage: waterbox/run-gate.sh [-d <SRB2 data folder>] [-m <miniBox checkout>] [-c <Chimera bundle>]
#   -d   the folder holding srb2.pk3, zones.pk3, characters.pk3 and music.pk3
#        (2.2.15's); default /usr/share/games/SRB2. The data is never the
#        core's to carry: the gate links it into build/gate/.
#   -m   miniBox (default $MINIBOX_DIR): the sandbox legs run core.wbx through
#        its host (build/native/run-wbx)
#   -c   a Chimera bundle (the folder with Chimera.exe), or a Chimera checkout's
#        installed build/ (meson install --libdir dll): the engine leg opens
#        the package through its dll/libchimera.so, as the frontend does
#
# The content: the game's start (the intro, 700 steps: its wipes, a frame a
# step) and Greenflower Zone Act 1 (-warp 1: its entry - the fade, the title
# card - and play: the level, its enemies, the HUD, Lua). No input yet.
#
# Legs:
#   equivalence  native == sandbox: every step's picture, the engine's tic, the
#                machine's clock and the lag count, on both contents; its teeth -
#                the native build on the host's clock is not the sandbox
#   steps        a step is a tic: every step moves the machine's clock exactly
#                one tic; the level's entry (the fade, the title card, the fade
#                in) is a run of lag steps with the game frozen, a frame of the
#                wipe each; in play every step reads input and runs one tic. Its
#                teeth - on the host's clock (where a sleep sleeps and a wipe
#                passes inside one step) the same checks fail
#   savestates   the sandbox's machine saved and loaded before every step
#                (rerecord), and moved to a new host mid-wipe (session: the
#                engine suspended on its own cothread), is the run without; its
#                teeth - a stale state (a step run twice) is not
#   input        the controller: waterbox/tests/menu-to-new-game.txt (Enter
#                through the intro, the title, the menus, into a new game) and gfz1-run.txt (Forward, Jump, the Turn axis in
#                Greenflower); each the same native, sandboxed, rerecorded and
#                in a new host. Its teeth - the run without the input is not
#   movement limits  the Forward Move and Side Move axes go to the game as one
#                more stick, so its own limits hold them (patches/0004): in
#                Greenflower, Forward Move 50 with Side Move 50, and Forward
#                Move 50 with the Strafe Right key, play as the Forward and
#                Strafe Right keys (the game keeps a diagonal inside its circle
#                of radius 50: 35 and 35), and -50 with -50 as Backward and
#                Strafe Left, native and sandboxed. Its teeth - 30 with 30 and
#                -50 with 2, which are inside what a stick can do, are neither
#                the keys' run nor -50 with 0 (without the patch the 50 and 50
#                run is not the keys' run)
#   turn in a slide  while the player slides in a water current, the Turn axis
#                does what the mouse does there: it moves him sideways and does
#                not turn the camera (patches/0004). In Greenflower with
#                tests/sliding.lua marking him as sliding, Turn 80 plays as Side
#                Move 20 and Turn 600 as Strafe Right, native and sandboxed. Its
#                teeth - without sliding.lua Turn 600 is not Strafe Right (and
#                without the patch neither pair is the same run)
#   look         the Aim axis looks up and down as the mouse does (patches/0004),
#                so Center View, which levels the view after the mouse, wins: Aim
#                2000 with Center View plays as Center View alone, native and
#                sandboxed. Its teeth - Aim 2000 alone is not the run without it
#   properties   the Game State domain, read by its property table as Chimera
#                reads it (RAM Watch, Lua's game.get): on Greenflower's movie
#                the player's position, momentum, angle and speed are what the
#                movie did (moved by Forward, lifted by Jump, turned only by
#                Turn; in the air, speed is the momentum's P_AproxDistance; the
#                thrust the controls add is 0 before Forward and points the way
#                the player faces while it is held, the total its length), and
#                with tests/timers.lua loaded the speed shoes, invincibility,
#                air and space timers and the conveyor and platform momenta are
#                what it set; on tests/spindash.txt the spindash charges from Min
#                Dash a tic at a time while Spin is held (Charging Spindash, a
#                bit of Player.Flags) and launches at its charge; with
#                tests/boss.lua loaded an Egg Mobile it spawns and hits reads
#                full health, then one less and flashing until its pain state
#                ends (the first MF_BOSS thinker, as the SRB2 TAS build finds
#                the boss), and Metal Sonic's dash mode counter is what it set;
#                every step's
#                block the same native, sandboxed and rerecorded. Its teeth -
#                the table with two fields swapped (angle and speed; thrust X
#                and Y; thrust and thrust X; air and
#                space; dash speed and max dash; boss health and max health)
#                does not pass
#   audio        the core's mixer: the intro's music and Greenflower's sounds are
#                heard (not silence), and the same native and sandboxed (every
#                leg compares the sound too: the run line carries its hash); a
#                GME song (GME's own test.nsf, from SRB2's libs/gme) and a
#                tracker module (libopenmpt's own test.mod), each in a PWAD the
#                gate makes and played with the console's tunes, and the start
#                with Music Preference MIDI (the game's own MIDI songs, on the
#                core's YM2612 player), the same native, sandboxed and
#                rerecorded. Its teeth - the Greenflower run without its jump,
#                and the start without the songs or with the digital ones, do
#                not sound the same
#   files        the machine's filesystem: a mounted autoexec.cfg writes a file
#                at start (before seal) and one 20 tics into play (after it),
#                and reads the first back; the save data export is those two
#                files, byte for byte the same native, sandboxed, rerecorded
#                and moved to a new host, and nothing is written to the host's
#                work folder. Its teeth - a run that ends before the second
#                write does not pass
#   ghosts       Greenflower's movie with Record Ghosts on exports
#                ghosts/001-MAP01-sonic.lmp (the level being played), the same
#                native, sandboxed and rerecorded, and the run is the run
#                without recording (every step's picture, sound, state and
#                Game State); that file in a project's Ghosts, with Ghosts
#                outside Record Attack on and no input, is where the recorded
#                player was at steps 100, 200 and 300, the player's Game State
#                is the run's without it, and the run is the same native,
#                sandboxed, rerecorded and in a new host; the same file named
#                MAP01-sonic-last.lmp is the replay folder's Last ghost, in
#                replay/main and in an add-on's replay/ghosttest (a SOC's
#                GameData), and Ghosts: Last Hide hides it. Its teeth - no
#                ghost with the setting off or on MAP02, the ghost of the run
#                without its jump is elsewhere, no ghost file without Record
#                Ghosts, and another input is another Game State
#   exports      core.wbx exports every call Chimera's engine requires of it
#                (source/engine/source/session.cpp's required proc() lookups:
#                Init, FrameAdvance, SetAxis, the five memory-domain calls, and
#                the getters waterbox.config names for video, audio and lag);
#                its teeth - a name the core does not export is reported missing
#   declaration  waterbox.config's controller is the core's (its buttons and
#                axes, in order, as GetButtonName/GetAxisName give them); its
#                teeth - a declaration with two buttons swapped does not pass
#   settings     the declared settings reach the engine as its options: with no
#                setting given, and with every declared default given, the
#                engine plays Manual (directionchar Movement, configanalog
#                Off), cam_speed 1.0, cam_dist 192, cam_height 40, fov 90, timerres Mania, flipcam Yes, autobrake On, musicpref
#                Digital, tutorialprompt Off, every ghost option Show, nothing
#                unlocked, Sonic; each other
#                value of each setting is the engine's option (read back with
#                run-native --print-cvar). Its teeth - another value is not the
#                default's
#   resolution   the resolution setting is the picture's alone: Greenflower's
#                movie at 320x200, 1280x800, 1920x1080 and 3840x2160, native and
#                sandboxed, plays one game (the state digest, every step) and
#                one sound, and every resolution draws its own picture; its
#                teeth - another input is another state
#   opengl       the OpenGL renderer (renderer opengl-hw) where no GPU bridge
#                is offered - run-wbx and run-native offer none - on
#                Greenflower's movie at 320x200: the log warns that there is no
#                bridge and that the machine draws in software, and the run is
#                the software renderer's, sandboxed and native. Its teeth - the
#                software renderer asked for warns of nothing
#   picture      Greenflower Zone Act 1 after 200 steps is drawn by the
#                software renderer as recorded in tests/gfz1-picture.json (the
#                average colour of each of 40 parts of the picture:
#                tests/check-picture.py); its teeth - Act 2's picture does not
#                pass. The engine leg does the same for opengl-hw
#   engine       (with -c) Chimera's own engine opens the package, as the
#                frontend's session does (the required exports, the declaration,
#                the firmware, Init), and runs the menus-to-new-game movie's
#                presses for 450 steps: the same lag count as run-native's.
#                opengl-hw with no bridge asked for warns and is the software
#                renderer's run; where the machine gives the engine a GL
#                context, opengl-hw through the bridge: a rewind and a
#                reopen make the renderer again and draw the
#                straight run, with at most 16 pixels different (SRB2's
#                renderer orders polygons by the driver's texture numbers: see
#                tests/engine-gpu-states.py, whose teeth - the core built
#                without the rebuild - were watched failing;
#                over 20 loads the renderer's OpenGL object numbers do not
#                rise, and two loads of one state save the same bytes. Their
#                teeth - the core as it was before 2026-12-16, which deleted no
#                number and kept the context's id in its states - were watched
#                failing: the highest texture number was 987 after 5 loads
#                and 3104 after 20, and 8 bytes differed; and Chimera's turbo
#                states check (chimera-run --check-turbo-states): Greenflower's
#                run played to tics 300, 600 and 900 drawing every frame and
#                drawing none, as Chimera's Turbo seek runs frames, stores
#                the same bytes at each. Its teeth - the picture buffer
#                allocated as ordinary memory instead of alloc_invisible - were
#                watched failing, with 256,199 bytes different at every tic
#   time         the machine's clock is its own: a 300 ms host stall mid-run
#                changes nothing, native and sandbox; its teeth - on the host's
#                clock the same stall changes the run
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/.." && pwd)"
data=/usr/share/games/SRB2
mb="${MINIBOX_DIR:-}"
bundle=""
while getopts d:m:c: o; do
	case "$o" in
	d) data="$OPTARG" ;;
	m) mb="$OPTARG" ;;
	c) bundle="$OPTARG" ;;
	*) sed -n '2,10p' "$0" >&2; exit 2 ;;
	esac
done

# absolute: the work folders link the data in, and a relative link resolves
# from the link's own folder
[ -d "$data" ] || { echo "no data folder at $data (-d; waterbox/fetch-data.sh makes one)" >&2; exit 1; }
data="$(cd "$data" && pwd)"

native="$root/build/native/run-native"
wbxhost="$root/build/native/run-wbx"
core="$root/build/guest/core.wbx"
for f in "$native" "$wbxhost"; do
	[ -x "$f" ] || { echo "build the native reference first: make -C waterbox -f native.mk MINIBOX_DIR=<miniBox>" >&2; exit 1; }
done
[ -f "$core" ] || { echo "build the core first: make -C waterbox -f guest.mk MINIBOX_DIR=<miniBox>" >&2; exit 1; }

# a work folder per content: the data linked in, and its settings
content() {
	dir="$root/build/gate/$1"
	mkdir -p "$dir"
	for f in srb2.pk3 zones.pk3 characters.pk3 music.pk3; do
		[ -f "$data/$f" ] || { echo "no $f in $data (-d names the SRB2 data folder)" >&2; exit 1; }
		ln -sf "$data/$f" "$dir/$f"
	done
	printf '%s\n' "$2" > "$dir/settings"
}
content intro '{}'
content gfz1 '{"warp": "1"}'
content files '{}'
content gme '{}'
python3 "$here/tests/make-wad.py" "$root/build/gate/gme/gmetest.wad" O_GMETST="$root/extern/SRB2/libs/gme/test.nsf"
printf 'addfile gmetest.wad\ntunes gmetst\n' > "$root/build/gate/gme/autoexec.cfg"
content mod '{}'
content midi '{"musicPref": "MIDI"}'
content props '{"warp": "1"}'
cp "$here/tests/timers.lua" "$root/build/gate/props/timers.lua"
printf 'addfile timers.lua\n' > "$root/build/gate/props/autoexec.cfg"
content sliding '{"warp": "1"}'
cp "$here/tests/sliding.lua" "$root/build/gate/sliding/sliding.lua"
printf 'addfile sliding.lua\n' > "$root/build/gate/sliding/autoexec.cfg"
content boss '{"warp": "1"}'
cp "$here/tests/boss.lua" "$root/build/gate/boss/boss.lua"
printf 'addfile boss.lua\n' > "$root/build/gate/boss/autoexec.cfg"
python3 "$here/tests/make-wad.py" "$root/build/gate/mod/modtest.wad" O_MODTST="$root/extern/openmpt/test/test.mod"
printf 'addfile modtest.wad\ntunes modtst\n' > "$root/build/gate/mod/autoexec.cfg"
printf 'saveconfig mine.cfg\nexec mine.cfg\nwait 20\nsaveconfig late.cfg\n' > "$root/build/gate/files/autoexec.cfg"
echo "data: $data"
echo "core: $core"

fail=0
pass() { echo "PASS $*"; }
bad() { echo "FAIL $*"; fail=1; }

# a run's step lines and its last line ("run <hash> tic <n> clock <c>")
# a run that prints nothing (a crash, a missing file) is an empty answer the
# legs then fail on - never a silent end of the gate (set -e)
nat() { w="$1"; shift; "$native" "$root/build/gate/$w" "$@" 2>/dev/null | grep -E '^(step|run) ' || true; }
box() { w="$1"; shift; "$wbxhost" "$core" "$root/build/gate/$w" "$@" 2>/dev/null | grep -E '^(step|run) ' || true; }

# ---- equivalence
for c in "intro 700" "gfz1 1000"; do
	set -- $c
	n="$(nat "$1" -n "$2" -p 50)"
	b="$(box "$1" -n "$2" -p 50)"
	if [ -n "$n" ] && [ "$n" = "$b" ]; then
		pass "equivalence: $1, $2 steps: native == sandbox ($(echo "$b" | tail -1))"
	else
		bad "equivalence: $1, $2 steps: native != sandbox"
		echo "$n" > "$root/build/gate/$1-native.txt"
		echo "$b" > "$root/build/gate/$1-sandbox.txt"
		echo "  (build/gate/$1-native.txt, build/gate/$1-sandbox.txt)"
	fi
done
n="$(nat gfz1 -n 200 -p 50 --host-clock)"
b="$(box gfz1 -n 200 -p 50)"
if [ "$n" != "$b" ]; then
	pass "equivalence teeth: the native build on the host's clock is not the sandbox"
else
	bad "equivalence teeth: the host's clock made no difference - the leg cannot fail"
fi

# ---- steps: on Greenflower Zone Act 1's entry and its first seconds of play.
# The step lines: "step <n> tic <t> clock <c> lag <l> picture <p>".
# Checked: every clock delta is one tic (1000000 units); at least 40 lag steps
# before step 70, none of which runs a tic; from step 80, every step reads
# input and runs exactly one tic.
steps_check() {
	awk '/^step/ {
		n = $2; t = $4; c = $6; l = $8
		if (n > 1) {
			if (c - pc != 1000000) clock++
			if (l > pl && t != pt) lagrun++
			if (n <= 70 && l > pl) entry++
			if (n >= 80 && (l != pl || t != pt + 1)) play++
		}
		pc = c; pt = t; pl = l
	}
	END {
		if (clock || lagrun || entry < 40 || play) {
			printf "clock-steps-not-one-tic=%d lag-steps-running-tics=%d entry-lag=%d play-steps-not-one-tic=%d\n", clock, lagrun, entry, play
			exit 1
		}
		printf "every step one tic of clock; %d lag steps on the entry, the game frozen; play one tic a step\n", entry
	}'
}
if r="$(nat gfz1 -n 200 -p 1 | steps_check)"; then pass "steps: native: $r"; else bad "steps: native: $r"; fi
if r="$(box gfz1 -n 200 -p 1 | steps_check)"; then pass "steps: sandbox: $r"; else bad "steps: sandbox: $r"; fi
if r="$(nat gfz1 -n 200 -p 1 --host-clock | steps_check)"; then
	bad "steps teeth: the host's clock passed the checks too - the leg cannot fail ($r)"
else
	pass "steps teeth: on the host's clock the checks fail ($r)"
fi

# ---- savestates: 150 steps of Greenflower's entry (the wipe, the title card)
# and play; the session moves at step 30, mid-wipe
plain="$(box gfz1 -n 150 -p 10)"
rr="$(box gfz1 -n 150 -p 10 --rerecord)"
[ -n "$plain" ] && [ "$plain" = "$rr" ] && pass "savestates: rerecord (a state saved and loaded before every step) is the run without" \
	|| bad "savestates: rerecord changed the run"
ss="$(box gfz1 -n 150 -p 10 --session-at 30)"
[ "$plain" = "$ss" ] && pass "savestates: session (a new host at step 30, mid-wipe) is the run without" \
	|| bad "savestates: the session changed the run"
stale="$(box gfz1 -n 150 -p 10 --stale-state 100)"
[ "$plain" != "$stale" ] && pass "savestates teeth: a stale state (step 100 run twice) changes the run" \
	|| bad "savestates teeth: a stale state changed nothing - the legs cannot fail"

# ---- input
tests="$here/tests"
for m in "intro menu-to-new-game 450" "gfz1 gfz1-run 260"; do
	set -- $m
	n="$(nat "$1" -n "$3" -p 25 --input "$tests/$2.txt")"
	b="$(box "$1" -n "$3" -p 25 --input "$tests/$2.txt")"
	r="$(box "$1" -n "$3" -p 25 --input "$tests/$2.txt" --rerecord)"
	s2="$(box "$1" -n "$3" -p 25 --input "$tests/$2.txt" --session-at 150)"
	if [ -n "$n" ] && [ "$n" = "$b" ] && [ "$n" = "$r" ] && [ "$n" = "$s2" ]; then
		pass "input: $2: native == sandbox == rerecord == session ($(echo "$n" | tail -1))"
	else
		bad "input: $2: the runs differ"
	fi
	none="$(nat "$1" -n "$3" -p 25)"
	[ "$n" != "$none" ] && pass "input teeth: $2: the run without the input is not the run with it" \
		|| bad "input teeth: $2: the input changed nothing - the leg cannot fail"
done

# ---- movement limits: the axes can make no more than the keys can
d="$root/build/gate/movement-limits"
mkdir -p "$d"
limin() { printf '80-200: %s\n120-130: Jump\n' "$2" > "$d/$1.txt"; }
limin keys 'Forward; Strafe Right'
limin axes 'Forward Move=50; Side Move=50'
limin mixed 'Forward Move=50; Strafe Right'
limin back-keys 'Backward; Strafe Left'
limin back-axes 'Forward Move=-50; Side Move=-50'
limin legal 'Forward Move=30; Side Move=30'
limin edge 'Forward Move=-50; Side Move=2'
limin edge-limited 'Forward Move=-50'
lim() { nat gfz1 -n 200 -p 25 --input "$d/$1.txt"; }
limbox() { box gfz1 -n 200 -p 25 --input "$d/$1.txt"; }
for c in "axes keys" "mixed keys" "back-axes back-keys"; do
	set -- $c
	a="$(lim "$1")"; k="$(lim "$2")"; ab="$(limbox "$1")"
	if [ -n "$a" ] && [ "$a" = "$k" ] && [ "$a" = "$ab" ]; then
		pass "movement limits: $1 plays as $2, native == sandbox ($(echo "$a" | tail -1))"
	else
		bad "movement limits: $1 is not $2's run (or native and sandbox differ): the axes go past what the keys can make"
	fi
done
[ "$(lim legal)" != "$(lim keys)" ] && pass "movement limits teeth: 30 and 30 is not the keys' run" \
	|| bad "movement limits teeth: 30 and 30 played as the keys - the leg cannot tell runs apart"
[ "$(lim edge)" != "$(lim edge-limited)" ] && pass "movement limits teeth: -50 and 2 is not -50 and 0" \
	|| bad "movement limits teeth: -50 and 2 played as -50 and 0 - a pair a joystick can make was limited"

# ---- turn in a slide: the axis moves him sideways there, as the mouse does
d="$root/build/gate/turn-in-slide"
mkdir -p "$d"
# from step 120: by then the level has run for 40 tics and sliding.lua marks him
slin() { printf '120-200: %s\n' "$2" > "$d/$1.txt"; }
slin turn-80 'Turn=80'
slin side-20 'Side Move=20'
slin turn-600 'Turn=600'
slin strafe-right 'Strafe Right'
sli() { nat "$1" -n 200 -p 25 --input "$d/$2.txt"; }
for c in "turn-80 side-20" "turn-600 strafe-right"; do
	set -- $c
	a="$(sli sliding "$1")"; k="$(sli sliding "$2")"; ab="$(box sliding -n 200 -p 25 --input "$d/$1.txt")"
	if [ -n "$a" ] && [ "$a" = "$k" ] && [ "$a" = "$ab" ]; then
		pass "turn in a slide: $1 plays as $2, native == sandbox ($(echo "$a" | tail -1))"
	else
		bad "turn in a slide: $1 is not $2's run (or native and sandbox differ): the game's mouse moves him sideways there"
	fi
done
[ "$(sli gfz1 turn-600)" != "$(sli gfz1 strafe-right)" ] \
	&& pass "turn in a slide teeth: on land Turn is not Strafe Right" \
	|| bad "turn in a slide teeth: Turn played as Strafe Right on land - the leg cannot fail"

# ---- look: the Aim axis is the mouse's look, and Center View levels it
d="$root/build/gate/look"
mkdir -p "$d"
lookin() { printf '80-200: %s\n' "$2" > "$d/$1.txt"; }
lookin aim 'Forward; Aim=2000'
lookin aim-center 'Forward; Aim=2000; Center View'
lookin center 'Forward; Center View'
lookin none 'Forward'
lk() { nat gfz1 -n 200 -p 25 --input "$d/$1.txt"; }
a="$(lk aim-center)"; k="$(lk center)"; ab="$(box gfz1 -n 200 -p 25 --input "$d/aim-center.txt")"
if [ -n "$a" ] && [ "$a" = "$k" ] && [ "$a" = "$ab" ]; then
	pass "look: Aim with Center View plays as Center View, native == sandbox ($(echo "$a" | tail -1))"
else
	bad "look: Aim with Center View is not Center View's run (or native and sandbox differ): the game levels the mouse's look"
fi
[ "$(lk aim)" != "$(lk none)" ] && pass "look teeth: Aim alone changes the run" \
	|| bad "look teeth: Aim alone changed nothing - the leg cannot fail"

# ---- world: the Objects and Level memory areas, read by the property table.
# They hold the player where Game State has it, and Greenflower Zone Act 1's
# lines as the map file has them; an object keeps its slot and ID from one
# step to the next; native, sandboxed and rerecorded give the same bytes.
# Teeth: Object.X and Object.Y swapped in the table does not pass.
g="$root/build/gate"
for n in 300 301; do
	nat gfz1 -n $n -p 0 --input "$tests/gfz1-run.txt" --world "$g/world-$n" --game-state "$g/world-$n.state" >/dev/null
done
box gfz1 -n 301 -p 0 --input "$tests/gfz1-run.txt" --world "$g/world-box" >/dev/null
box gfz1 -n 301 -p 0 --input "$tests/gfz1-run.txt" --rerecord --world "$g/world-re" >/dev/null
r="$(python3 "$tests/check-world.py" "$g/world-300" "$g/world-301" "$data/zones.pk3" 2>&1 || true)"
if [ "${r#ok}" != "$r" ] && cmp -s "$g/world-301.objects" "$g/world-box.objects" && cmp -s "$g/world-301.level" "$g/world-box.level" \
	&& cmp -s "$g/world-301.objects" "$g/world-re.objects" && cmp -s "$g/world-301.level" "$g/world-re.level"; then
	pass "world: $r; native == sandbox == rerecord"
else
	bad "world: $r (or the areas differ native, sandboxed, rerecorded)"
fi
r="$(python3 "$tests/check-world.py" "$g/world-300" "$g/world-301" "$data/zones.pk3" --swap "Object.X" "Object.Y" 2>&1 || true)"
case "$r" in
FAIL*) pass "world teeth: Object.X and Object.Y swapped in the table: $r" ;;
*) bad "world teeth: Object.X and Object.Y swapped in the table still passed: $r" ;;
esac

# ---- properties: the Game State domain, by its property table
g="$root/build/gate"
nat gfz1 -n 400 -p 0 --input "$tests/gfz1-run.txt" --game-state "$g/props-movie-native.bin" >/dev/null
box gfz1 -n 400 -p 0 --input "$tests/gfz1-run.txt" --game-state "$g/props-movie-sandbox.bin" >/dev/null
box gfz1 -n 400 -p 0 --input "$tests/gfz1-run.txt" --rerecord --game-state "$g/props-movie-rerecord.bin" >/dev/null
nat props -n 260 -p 0 --input "$tests/gfz1-run.txt" --game-state "$g/props-timers-native.bin" >/dev/null
box props -n 260 -p 0 --input "$tests/gfz1-run.txt" --game-state "$g/props-timers-sandbox.bin" >/dev/null
nat gfz1 -n 160 -p 0 --input "$tests/spindash.txt" --game-state "$g/props-spindash-native.bin" >/dev/null
box gfz1 -n 160 -p 0 --input "$tests/spindash.txt" --game-state "$g/props-spindash-sandbox.bin" >/dev/null
box gfz1 -n 160 -p 0 --input "$tests/spindash.txt" --rerecord --game-state "$g/props-spindash-rerecord.bin" >/dev/null
nat boss -n 200 -p 0 --game-state "$g/props-boss-native.bin" >/dev/null
box boss -n 200 -p 0 --game-state "$g/props-boss-sandbox.bin" >/dev/null
box boss -n 200 -p 0 --rerecord --game-state "$g/props-boss-rerecord.bin" >/dev/null
same() { cmp -s "$1" "$2" && cmp -s "$1.json" "$2.json"; }
for kind in movie timers spindash boss; do
	r="$(python3 "$tests/check-properties.py" "$g/props-$kind-native.bin" "$kind" 2>&1 || true)"
	if [ "${r#ok}" != "$r" ] && same "$g/props-$kind-native.bin" "$g/props-$kind-sandbox.bin" \
		&& { [ "$kind" = timers ] || same "$g/props-$kind-native.bin" "$g/props-$kind-rerecord.bin"; }; then
		pass "properties: $r; every step's block native == sandbox$([ "$kind" = timers ] || echo ' == rerecord')"
	else
		bad "properties: $kind: $r (or the blocks differ native, sandboxed, rerecorded)"
	fi
done
for t in "movie|Player.Angle|Player.Speed" "movie|Player.Thrust X|Player.Thrust Y" "movie|Player.Thrust|Player.Thrust X" "timers|Timers.Air|Timers.Space" "spindash|Player.Dash Speed|Player.Max Dash" "boss|Boss.Health|Boss.Max Health"; do
	IFS='|' read -r kind a b <<EOT
$t
EOT
	set -- "$kind" "$a" "$b"
	r="$(python3 "$tests/check-properties.py" "$g/props-$1-native.bin" "$1" --swap "$2" "$3" 2>&1 || true)"
	case "$r" in
	FAIL*) pass "properties teeth: $2 and $3 swapped in the table: $r" ;;
	*) bad "properties teeth: $2 and $3 swapped in the table still passed: $r" ;;
	esac
done

# ---- audio
field() { echo "$1" | tail -1 | awk -v k="$2" '{for (i = 1; i < NF; i++) if ($i == k) print $(i + 1)}'; }
ni="$(nat intro -n 700 -p 0)"
bi="$(box intro -n 700 -p 0)"
ng="$(nat gfz1 -n 200 -p 0 --input "$tests/gfz1-run.txt")"
if [ "$(field "$ni" peak)" -gt 1000 ] && [ "$(field "$ng" peak)" -gt 1000 ] \
	&& [ "$(field "$ni" audio)" = "$(field "$bi" audio)" ]; then
	pass "audio: the intro's music (peak $(field "$ni" peak)) and Greenflower's sounds (peak $(field "$ng" peak)) are heard, native == sandbox"
else
	bad "audio: silent, or native != sandbox ('$ni' / '$bi' / '$ng')"
fi
printf '80-260: Forward\n180-220: Turn=-600\n' > "$root/build/gate/gfz1-nojump.txt"
nj="$(nat gfz1 -n 200 -p 0 --input "$root/build/gate/gfz1-nojump.txt")"
[ "$(field "$nj" audio)" != "$(field "$ng" audio)" ] && pass "audio teeth: without its jump, Greenflower does not sound the same" \
	|| bad "audio teeth: the jump changed no sound - the leg cannot fail"

for song in "gme GME song (test.nsf)" "mod tracker module (test.mod)"; do
	set -- $song
	c="$1"
	shift
	nc="$(nat "$c" -n 300 -p 10)"
	bc="$(box "$c" -n 300 -p 10)"
	rc="$(box "$c" -n 300 -p 10 --rerecord)"
	if [ "$(field "$nc" peak)" -gt 1000 ] && [ "$nc" = "$bc" ] && [ "$nc" = "$rc" ]; then
		pass "audio: a $* is heard, native == sandbox == rerecord ($(echo "$nc" | tail -1))"
	else
		bad "audio: the $* is silent or differs ('$(echo "$nc" | tail -1)' / '$(echo "$bc" | tail -1)' / '$(echo "$rc" | tail -1)')"
	fi
	[ "$(field "$nc" audio)" != "$(field "$ni" audio)" ] && pass "audio teeth: the start with the $* does not sound like the start without it" \
		|| bad "audio teeth: the $* changed no sound - the leg cannot fail"
done

# the start with Music Preference MIDI: the intro's MIDI song (D__INTRO, from
# 8.6 s) on the core's YM2612 player, over the same 700 steps as the digital
# start - the same game, another sound
nm="$(nat midi -n 700 -p 10)"
bm="$(box midi -n 700 -p 10)"
rm7="$(box midi -n 700 -p 10 --rerecord)"
if [ "$(field "$nm" peak)" -gt 1000 ] && [ "$nm" = "$bm" ] && [ "$nm" = "$rm7" ]; then
	pass "audio: the intro's MIDI song (Music Preference MIDI) is heard, native == sandbox == rerecord ($(echo "$nm" | tail -1))"
else
	bad "audio: the intro's MIDI song is silent or differs ('$(echo "$nm" | tail -1)' / '$(echo "$bm" | tail -1)' / '$(echo "$rm7" | tail -1)')"
fi
if [ "$(field "$nm" audio)" != "$(field "$ni" audio)" ] && [ "$(field "$nm" run)" = "$(field "$ni" run)" ] \
	&& [ "$(field "$nm" state)" = "$(field "$ni" state)" ]; then
	pass "audio teeth: the start with MIDI plays the digital start's game (pictures, state) and does not sound like it"
else
	bad "audio teeth: Music Preference MIDI changed no sound, or changed the game ('$(echo "$nm" | tail -1)' / '$(echo "$ni" | tail -1)')"
fi

# ---- files: the save data export of 200 steps, every way
sd="$root/build/gate/savedata"
rm -rf "$sd"
before="$(ls -A "$root/build/gate/files")"
nat files -n 200 -p 0 --savedata-out "$sd/native" >/dev/null
box files -n 200 -p 0 --savedata-out "$sd/sandbox" >/dev/null
box files -n 200 -p 0 --rerecord --savedata-out "$sd/rerecord" >/dev/null
box files -n 200 -p 0 --session-at 100 --savedata-out "$sd/session" >/dev/null
box files -n 50 -p 0 --savedata-out "$sd/short" >/dev/null
listing() { (cd "$sd/$1" 2>/dev/null && find . -type f | sort | xargs -r md5sum); }
want="$(printf '%s\n' ./late.cfg ./mine.cfg)"
names() { listing "$1" | awk '{print $2}'; }
n="$(listing native)"
if [ "$(names native)" = "$want" ] && [ "$n" = "$(listing sandbox)" ] && [ "$n" = "$(listing rerecord)" ] \
	&& [ "$n" = "$(listing session)" ] && [ "$before" = "$(ls -A "$root/build/gate/files")" ]; then
	pass "files: the export (mine.cfg before seal, late.cfg after) is the same native, sandboxed, rerecorded and in a new host; the host's folder untouched"
else
	bad "files: the exports differ, or are not mine.cfg and late.cfg, or the host's folder changed (build/gate/savedata)"
fi
[ "$(names short)" != "$want" ] && pass "files teeth: a run ending before the second write does not pass" \
	|| bad "files teeth: the short run passed - the leg cannot fail"

# ---- ghosts: Greenflower's movie recorded as a ghost, and played back
gh="$root/build/gate/ghosts"
rm -rf "$gh"
mkdir -p "$gh"
content ghostrec '{"warp": "1", "recordGhosts": true}'
content ghostplay '{"warp": "1", "ghostsInNormalPlay": true}'
# recording: the export has the level being played, the same native,
# sandboxed and rerecorded; and the game is the one without the recording
# (every step's picture, sound and state, and the Game State block)
rn="$(nat ghostrec -n 400 -p 25 --input "$tests/gfz1-run.txt" --savedata-out "$gh/native" --game-state "$gh/rec.bin")"
rb="$(box ghostrec -n 400 -p 25 --input "$tests/gfz1-run.txt" --savedata-out "$gh/sandbox")"
rr="$(box ghostrec -n 400 -p 25 --input "$tests/gfz1-run.txt" --rerecord --savedata-out "$gh/rerecord")"
plain="$(nat gfz1 -n 400 -p 25 --input "$tests/gfz1-run.txt" --game-state "$gh/plain.bin")"
glist() { (cd "$gh/$1" 2>/dev/null && find . -type f | sort | xargs -r md5sum); }
ghost="$gh/native/ghosts/001-MAP01-sonic.lmp"
if [ "$(glist native | awk '{print $2}')" = ./ghosts/001-MAP01-sonic.lmp ] && [ "$(glist native)" = "$(glist sandbox)" ] \
	&& [ "$(glist native)" = "$(glist rerecord)" ] && [ -n "$rn" ] && [ "$rn" = "$rb" ] && [ "$rn" = "$rr" ] \
	&& [ "$rn" = "$plain" ] && cmp -s "$gh/rec.bin" "$gh/plain.bin"; then
	pass "ghosts: Record Ghosts exports ghosts/001-MAP01-sonic.lmp ($(wc -c < "$ghost") bytes), the same native, sandboxed and rerecorded, and the run is the one without recording"
else
	bad "ghosts: the recording's export differs or is not ghosts/001-MAP01-sonic.lmp, or recording changed the run (build/gate/ghosts)"
fi
# playing it: in a run with no input, the ghost is where the recorded player
# was (Player.X, Y, Z by the property table) at steps 100, 200 and 300; the
# player's own game is the run without the ghost; the same native, sandboxed,
# rerecorded and in a new host
cp "$ghost" "$root/build/gate/ghostplay/tasrun.lmp" 2>/dev/null || true
cp "$ghost" "$root/build/gate/ghostplay/MAP01-sonic-last.lmp" 2>/dev/null || true
printf 'MAINCFG CATEGORY\nGameData = ghosttest.dat\n' > "$root/build/gate/ghostplay/gamedata.soc"
gslots() { printf '%s\n' "$1" > "$root/build/gate/ghostplay/slots"; }
gset() { printf '%s\n' "$1" > "$root/build/gate/ghostplay/settings"; }
ghosts_at() { "$native" "$root/build/gate/ghostplay" -n "$1" -p 0 --print-ghosts 2>/dev/null | grep '^ghosts' || true; }
player_at() {
	python3 -c 'import json,struct,sys
t={p["name"]:p for p in json.load(open(sys.argv[1]+".json"))["properties"]}
d=open(sys.argv[1],"rb").read(); n=int(sys.argv[2]); size=len(d)//int(sys.argv[3]); o=(n-1)*size
print(",".join(str(struct.unpack_from("<i",d,o+t["Player."+a]["offset"])[0]) for a in "XYZ"))' "$1" "$2" "$3"
}
gslots '{"ghosts": ["tasrun.lmp"]}'
gset '{"warp": "1", "ghostsInNormalPlay": true}'
ok=1
for n in 100 200 300; do
	g="$(ghosts_at $n)"
	want="$(player_at "$gh/rec.bin" $n 400)"
	case "$g" in "ghosts 1 folder main $want") ;; *) ok=0; echo "  step $n: '$g', the recorded player at $want" ;; esac
done
nat ghostplay -n 400 -p 0 --game-state "$gh/play.bin" >/dev/null
nat gfz1 -n 400 -p 0 --game-state "$gh/still.bin" >/dev/null
cmp -s "$gh/play.bin" "$gh/still.bin" || { ok=0; echo "  the ghost changed the player's game (Game State)"; }
pn="$(nat ghostplay -n 300 -p 25)"
pb="$(box ghostplay -n 300 -p 25)"
pr="$(box ghostplay -n 300 -p 25 --rerecord)"
ps="$(box ghostplay -n 300 -p 25 --session-at 150)"
{ [ -n "$pn" ] && [ "$pn" = "$pb" ] && [ "$pn" = "$pr" ] && [ "$pn" = "$ps" ]; } || { ok=0; echo "  the ghost's run differs native, sandboxed, rerecorded, in a new host"; }
[ "$ok" = 1 ] && pass "ghosts: the exported ghost, in a project's Ghosts, is where the recorded player was at steps 100, 200 and 300; the player's game is the one without it; native == sandbox == rerecord == session" \
	|| bad "ghosts: the ghost did not play back as it was recorded"
# a file named as Record Attack names its replays is the replay folder's, by
# the ghost settings, whatever the folder: "main", or "ghosttest" when an
# add-on brings its own game data
gslots '{"ghosts": ["MAP01-sonic-last.lmp"]}'
f1="$(ghosts_at 200)"
gslots '{"ghosts": ["MAP01-sonic-last.lmp"], "addons": ["gamedata.soc"]}'
f2="$(ghosts_at 200)"
gset '{"warp": "1", "ghostsInNormalPlay": true, "ghostLast": "Hide"}'
f3="$(ghosts_at 200)"
case "$f1|$f2|$f3" in
"ghosts 1 folder main "*"|ghosts 1 folder ghosttest "*"|ghosts 0 folder ghosttest")
	pass "ghosts: MAP01-sonic-last.lmp is the replay folder's Last ghost, in replay/main and in an add-on's replay/ghosttest, and Ghosts: Last Hide hides it" ;;
*) bad "ghosts: the replay folder's ghost: '$f1' / '$f2' / '$f3'" ;;
esac
# teeth: the ghost is not shown with the setting off, nor on another map; a
# ghost of another run is not where this one's player was; without Record
# Ghosts nothing is recorded; another input is another Game State
gslots '{"ghosts": ["tasrun.lmp"]}'
gset '{"warp": "1"}'
t1="$(ghosts_at 200)"
gset '{"warp": "2", "ghostsInNormalPlay": true}'
t2="$(ghosts_at 200)"
nat ghostrec -n 400 -p 0 --input "$root/build/gate/gfz1-nojump.txt" --savedata-out "$gh/other" >/dev/null
cp "$gh/other/ghosts/001-MAP01-sonic.lmp" "$root/build/gate/ghostplay/tasrun.lmp" 2>/dev/null || true
gset '{"warp": "1", "ghostsInNormalPlay": true}'
t3="$(ghosts_at 200)"
nat gfz1 -n 400 -p 0 --input "$tests/gfz1-run.txt" --savedata-out "$gh/off" >/dev/null
t4="$(glist off | grep -c ghosts/ || true)"
nat gfz1 -n 400 -p 0 --input "$root/build/gate/gfz1-nojump.txt" --game-state "$gh/nojump.bin" >/dev/null
if [ "${t1%% folder*}" = "ghosts 0" ] && [ "${t2%% folder*}" = "ghosts 0" ] && [ "${t3#ghosts 1 }" != "folder main $(player_at "$gh/rec.bin" 200 400)" ] \
	&& [ "${t3%% folder*}" = "ghosts 1" ] && [ "$t4" = 0 ] && ! cmp -s "$gh/nojump.bin" "$gh/plain.bin"; then
	pass "ghosts teeth: no ghost with Ghosts outside Record Attack off or on MAP02; the ghost of a run without its jump is elsewhere; no ghost file without Record Ghosts; another input is another Game State"
else
	bad "ghosts teeth: '$t1' / '$t2' / '$t3' / $t4 ghost files without Record Ghosts - the test cannot fail"
fi

# ---- exports: what Chimera's engine refuses to open a core without
exported="$(nm --defined-only "$core" | awk '$2 ~ /^[TtDdBb]$/ {print $3}' | sort -u)"
missing_from() {
	for name in "$@"; do
		# a heredoc, not a pipe: grep -q leaves at the first match, and an echo
		# still writing to it is an I/O error on every name
		grep -qx "$name" <<EOF || printf '%s ' "$name"
$exported
EOF
	done
}
required="$(python3 -c 'import json,sys; c=json.load(open(sys.argv[1]))
names=["Init","FrameAdvance","SetAxis","GetMemoryDomainCount","GetMemoryDomainName","GetMemoryDomainPtr",
 "GetMemoryDomainSize","GetMemoryDomainWritable",c["video"]["getBgra"],c["audio"]["get"],c["lag"]["inputWasRead"]]
if len(c["input"]["buttons"])>64: names.append("SetButton")
print(" ".join(names))' "$here/waterbox.config")"
m="$(missing_from $required)"
[ -z "$m" ] && pass "exports: core.wbx exports every call the engine requires ($(echo $required | wc -w))" \
	|| bad "exports: core.wbx does not export: $m"
[ -n "$(missing_from GetNothingAtAll)" ] && pass "exports teeth: a name the core does not export is reported missing" \
	|| bad "exports teeth: a missing name was not reported - the leg cannot fail"

# ---- declaration: the controller the package declares is the core's
decl="$here/waterbox.config"
declared() { python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); i=c["input"]
print("\n".join(["button "+b for b in i["buttons"]]+["axis "+a["name"] for a in i["axes"]]))' "$1"; }
core_input="$("$native" --list-input)"
if [ "$(declared "$decl")" = "$core_input" ]; then
	pass "declaration: waterbox.config's controller is the core's ($(echo "$core_input" | grep -c ^button) buttons, $(echo "$core_input" | grep -c ^axis) axes, in order)"
else
	bad "declaration: waterbox.config's controller is not the core's"
fi
python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); b=c["input"]["buttons"]; b[0],b[1]=b[1],b[0]; json.dump(c,open(sys.argv[2],"w"))' "$decl" "$root/build/gate/swapped.config"
[ "$(declared "$root/build/gate/swapped.config")" != "$core_input" ] && pass "declaration teeth: a declaration with two buttons swapped does not pass" \
	|| bad "declaration teeth: the swapped declaration passed - the leg cannot fail"

# ---- settings: each declared setting is the engine's option
content settings '{"warp": "1"}'
cvars() {
	printf '%s\n' "$1" > "$root/build/gate/settings/settings"
	"$native" "$root/build/gate/settings" -n 5 -p 0 --print-cvar directionchar --print-cvar configanalog \
		--print-cvar cam_speed --print-cvar cam_dist --print-cvar cam_height --print-cvar fov --print-cvar timerres --print-cvar flipcam --print-cvar autobrake --print-cvar musicpref --print-cvar tutorialprompt \
		--print-cvar ghost_besttime --print-cvar ghost_bestscore --print-cvar ghost_bestrings --print-cvar ghost_last --print-cvar ghost_guest 2>/dev/null \
		| grep '^cvar' | tr '\n' ' '
}
want="cvar directionchar Movement cvar configanalog Off cvar cam_speed 1.00000 cvar cam_dist 192.00000 cvar cam_height 40.00000 cvar fov 90.00000 cvar timerres Mania cvar flipcam Yes cvar autobrake On cvar musicpref Digital cvar tutorialprompt Off cvar ghost_besttime Show cvar ghost_bestscore Show cvar ghost_bestrings Show cvar ghost_last Show cvar ghost_guest Show "
none="$(cvars '{"warp": "1"}')"
defaults="$(python3 -c 'import json,sys; c=json.load(open(sys.argv[1])); d={s["name"]:s["default"] for s in c["settings"]}; d["warp"]="1"; print(json.dumps(d))' "$decl")"
explicit="$(cvars "$defaults")"
if [ "$none" = "$want" ] && [ "$explicit" = "$want" ]; then
	pass "settings: the defaults, absent or given, are Manual, cam_speed 1.0, cam_dist 192, cam_height 40, fov 90, timerres Mania, flipcam Yes, autobrake On, musicpref Digital, every ghost option Show"
else
	bad "settings: the defaults are not what they should be: absent '$none', given '$explicit', want '$want'"
fi
ok=1
for v in "playStyle Strafe directionchar Camera configanalog Off" "playStyle Automatic directionchar Movement configanalog On" \
	"playStyle 'Old Analog' directionchar Camera configanalog On" "cameraSpeed 0.3 cam_speed 0.30000" "cameraSpeed 0 cam_speed 0.00000" \
	"cameraDistance 320 cam_dist 320.00000" "cameraHeight 64.5 cam_height 64.50000" \
	"fov 120 fov 120.00000" "fov 30 fov 60.00000" "fov 200 fov 179.00000" \
	"scoreTimeRings Classic timerres Classic" "scoreTimeRings Centiseconds timerres Centiseconds" "scoreTimeRings Tics timerres Tics" \
	"flipCamera false flipcam No" "autoBrake false autobrake Off" "musicPref MIDI musicpref MIDI" \
	"ghostBestTime Hide ghost_besttime Hide" "ghostBestTime 'Show All' ghost_besttime 'Show All'" \
	"ghostBestScore 'Show All' ghost_bestscore 'Show All'" "ghostBestRings Hide ghost_bestrings Hide" \
	"ghostLast 'Show All' ghost_last 'Show All'" "ghostGuest Hide ghost_guest Hide"; do
	eval "set -- $v"
	key="$1"; val="$2"; shift 2
	case "$val" in [0-9]*|true|false) js="$val" ;; *) js="\"$val\"" ;; esac
	got="$(cvars "{\"warp\": \"1\", \"$key\": $js}")"
	while [ $# -gt 0 ]; do
		case "$got" in *"cvar $1 $2 "*) ;; *) ok=0; echo "  $key=$val: want $1 $2, got '$got'" ;; esac
		shift 2
	done
done
# the unlocks are the game data's (run-native --print-unlocks); none by default
unlocks() {
	printf '%s\n' "$1" > "$root/build/gate/settings/settings"
	"$native" "$root/build/gate/settings" -n 5 -p 0 --print-unlocks 2>/dev/null | grep '^unlocks'
}
for v in '{}|recordattack 0 nights 0 skins 0/' '{"unlockModes": true}|recordattack 1 nights 1 skins 0/' \
	'{"unlockCharacters": true}|recordattack 0 nights 0 skins 3/3' '{"unlockAll": true}|recordattack 1 nights 1 skins 3/3 all 24/24' \
	'{}|ramaps 0' '{"unlockMaps": true}|all 0/24 ramaps 28'; do
	got="$(unlocks "$(echo "${v%%|*}" | sed 's/^{/{"warp": "1", /; s/, }$/}/')")"
	case "$got" in *"${v#*|}"*) ;; *) ok=0; echo "  ${v%%|*}: want '${v#*|}', got '$got'" ;; esac
done
# the character Start Map plays as: the player's skin in the level; a locked
# one needs the characters unlocked, an unknown one is the game's default
skin() {
	printf '%s\n' "$1" > "$root/build/gate/settings/settings"
	"$native" "$root/build/gate/settings" -n 100 -p 0 --print-skin 2>/dev/null | grep '^skin'
}
for v in '{"warp": "1"}|sonic' '{"warp": "1", "skin": "knuckles"}|knuckles' '{"warp": "1", "skin": "amy"}|sonic' \
	'{"warp": "1", "skin": "amy", "unlockCharacters": true}|amy' '{"warp": "1", "skin": "nobody"}|sonic'; do
	got="$(skin "${v%%|*}")"
	[ "$got" = "skin ${v#*|}" ] || { ok=0; echo "  ${v%%|*}: want skin ${v#*|}, got '$got'"; }
done
case "$(cvars '{"warp": "1"}')" in *"cvar tutorialprompt Off "*) ;; *) ok=0; echo "  tutorialprompt is not Off by default" ;; esac
case "$(cvars '{"warp": "1", "tutorialPrompt": true}')" in *"cvar tutorialprompt On "*) ;; *) ok=0; echo "  tutorialPrompt true is not On" ;; esac
[ "$ok" = 1 ] && pass "settings: every other value of every setting is the engine's option (22 values, fov clamped to 60..179), tutorialprompt, the unlocks (the game data's; every Record Attack map, the menu's), and the Start Map character (5 cases)" \
	|| bad "settings: a value did not reach the engine"
[ "$(cvars '{"warp": "1", "scoreTimeRings": "Classic"}')" != "$want" ] && pass "settings teeth: another value is not the default's" \
	|| bad "settings teeth: a value changed nothing - the leg cannot fail"

# ---- resolution: the picture's alone
content res '{"warp": "1"}'
states="" sounds="" pictures=""
for r in 320x200 1280x800 1920x1080 3840x2160; do
	printf '{"warp": "1", "resolution": "%s"}\n' "$r" > "$root/build/gate/res/settings"
	for build in nat box; do
		l="$($build res -n 260 -p 0 --input "$tests/gfz1-run.txt" | tail -1)"
		states="$states $(field "$l" state)"
		sounds="$sounds $(field "$l" audio)"
		[ "$build" = nat ] && pictures="$pictures $(field "$l" run)"
	done
done
one() { echo $1 | tr ' ' '\n' | sort -u | wc -l; }
if [ "$(one "$states")" = 1 ] && [ "$(one "$sounds")" = 1 ] && [ "$(one "$pictures")" = 4 ]; then
	pass "resolution: 320x200 to 3840x2160, native and sandboxed: one game state ($(echo $states | cut -d' ' -f1)), one sound, four pictures"
else
	bad "resolution: states '$states', sounds '$sounds', pictures '$pictures'"
fi
printf '{"warp": "1", "resolution": "1280x800"}\n' > "$root/build/gate/res/settings"
other="$(field "$(nat res -n 260 -p 0 --input "$root/build/gate/gfz1-nojump.txt" | tail -1)" state)"
[ "$other" != "$(echo $states | cut -d' ' -f1)" ] && pass "resolution teeth: another input is another game state" \
	|| bad "resolution teeth: the state digest did not see another input - the leg cannot fail"

# ---- opengl: the OpenGL renderer with no GPU bridge (neither harness offers one)
content gl '{"warp": "1", "renderer": "opengl-hw", "resolution": "320x200"}'
content glsoft '{"warp": "1", "resolution": "320x200"}'
nobridge="WARNING: no GPU bridge for the OpenGL renderer"
fallback="WARNING: OpenGL did not start; drawing in software"
boxgl="$("$wbxhost" "$core" "$root/build/gate/gl" -n 200 -p 10 --input "$tests/gfz1-run.txt" 2>&1)"
boxsoft="$("$wbxhost" "$core" "$root/build/gate/glsoft" -n 200 -p 10 --input "$tests/gfz1-run.txt" 2>&1)"
if echo "$boxgl" | grep -q "$nobridge" && echo "$boxgl" | grep -q "$fallback" \
	&& [ -n "$(echo "$boxsoft" | grep '^run ')" ] \
	&& [ "$(echo "$boxgl" | grep -E '^(step|run) ')" = "$(echo "$boxsoft" | grep -E '^(step|run) ')" ]; then
	pass "opengl: with no GPU bridge, opengl-hw warns in the log and is the software renderer's run (sandboxed)"
else
	bad "opengl: opengl-hw with no bridge did not warn, or is not the software renderer's run"
fi
echo "$boxsoft" | grep -q "WARNING" && bad "opengl teeth: the software renderer warns too - the leg cannot fail" \
	|| pass "opengl teeth: the software renderer asked for warns of nothing"
natgl="$("$native" "$root/build/gate/gl" -n 200 -p 10 --input "$tests/gfz1-run.txt" 2>&1)"
natsoft="$(nat glsoft -n 200 -p 10 --input "$tests/gfz1-run.txt")"
if echo "$natgl" | grep -q "$fallback" \
	&& [ "$(echo "$natgl" | grep -E '^(step|run) ')" = "$natsoft" ]; then
	pass "opengl: the native reference has no GL, warns, and draws in software"
else
	bad "opengl: the native reference did not fall back to software as it says"
fi

# ---- picture: Greenflower Zone Act 1 as the software renderer draws it
content gfz2 '{"warp": "2", "resolution": "320x200"}'
picture() { python3 "$tests/check-picture.py" "$1" "$tests/gfz1-picture.json" "$2" 2>&1; }
shot() { rm -f "$root/build/gate/$2.ppm"; box "$1" -n 200 -p 0 --ppm "$root/build/gate/$2.ppm" >/dev/null; }
shot glsoft gfz1-software
shot gfz2 gfz2-software
if r="$(picture "$root/build/gate/gfz1-software.ppm" software)"; then
	pass "picture: the software renderer draws Greenflower Zone Act 1 ($r)"
else
	bad "picture: the software renderer's Greenflower Zone Act 1 is not as recorded: $r (build/gate/gfz1-software.ppm)"
fi
if r="$(picture "$root/build/gate/gfz2-software.ppm" software)"; then
	bad "picture teeth: Act 2 passes as Act 1 - the leg cannot fail"
else
	pass "picture teeth: Act 2's picture is not Act 1's ($r)"
fi

# ---- engine: the package through Chimera's libchimera
if [ -n "$bundle" ]; then
	sh "$here/build-package.sh" -m "${mb:-$MINIBOX_DIR}" -o "$root/build/gate/package" >/dev/null
	e="$(LD_LIBRARY_PATH="$bundle/dll" python3 "$here/tests/engine-open.py" "$bundle/dll/libchimera.so" \
		"$root/build/gate/package/srb2.chimeraCore" "$data" 450 | grep "^450 steps" || true)"
	nl="$(field "$(nat intro -n 450 -p 0 --input "$tests/menu-to-new-game.txt")" lag)"
	# which Chimera: a bundle's BUILD.txt, or a checkout's commit (its build/ is
	# the -c folder)
	which="$(head -2 "$bundle/BUILD.txt" 2>/dev/null | tail -1 | awk '{print $2}' | cut -c1-8)"
	[ -n "$which" ] || which="$(git -C "$bundle/.." rev-parse --short=8 HEAD 2>/dev/null || echo unknown)"
	case "$e" in
	"450 steps ($nl lag)"*) pass "engine: Chimera's engine ($which) opens the package and runs the menus into a new game: $e" ;;
	*) bad "engine: '$e' (run-native's lag: $nl)" ;;
	esac

	# A Turbo seek runs frames without drawing them and stores states on the
	# way: each must be the same bytes as a state stored after the same frames
	# drawn (Chimera's check; the picture handed out is in no state). The
	# project is Greenflower Zone Act 1's run, made as Chimera's New Project
	# makes one.
	tp="$root/build/gate/turbo"
	rm -rf "$tp"; mkdir -p "$tp"
	python3 -I "$tests/make-chimera-movie.py" "$here/waterbox.config" "$tests/gfz1-run.txt" 1000 > "$tp/gfz1.txt"
	tfw="--firmware srb2.pk3=$data/srb2.pk3 --firmware zones.pk3=$data/zones.pk3 --firmware characters.pk3=$data/characters.pk3 --firmware music.pk3=$data/music.pk3"
	# shellcheck disable=SC2086
	if "$bundle/dll/chimera-run" --new-project "$tp/p.chimeraProject" "$root/build/gate/package/srb2.chimeraCore" --movie "$tp/gfz1.txt" \
		--settings '{"warp": "1", "resolution": "320x200"}' $tfw > "$tp/new.out" 2>&1 \
		&& ( cd "$tp" && "$bundle/dll/chimera-run" --project "$tp/p.chimeraProject" "$root/build/gate/package/srb2.chimeraCore" $tfw \
			--check-turbo-states 300,600,900 ) > "$tp/turbo.out" 2>&1; then
		pass "engine: states stored at tics 300, 600 and 900 of Greenflower's run are the same bytes drawn or not (chimera-run --check-turbo-states: $(grep '^turbo-states: ' "$tp/turbo.out" | sed 's/^turbo-states: //'))"
	else
		bad "engine: turbo states: $(grep -m1 '^turbo-states frame .*differs' "$tp/turbo.out") $(grep -m1 '^chimera-run: ' "$tp/new.out" "$tp/turbo.out")"
	fi

	# opengl-hw: the renderer through Chimera's GPU bridge, where this machine
	# gives the engine a context (none: SKIP, it is the machine's, not the
	# core's); with no bridge asked for, opengl-hw warns and draws in software
	pkg="$root/build/gate/package/srb2.chimeraCore"
	eo() { LD_LIBRARY_PATH="$bundle/dll" python3 "$here/tests/engine-open.py" "$bundle/dll/libchimera.so" "$pkg" "$data" "$@" 2>&1; }
	softrun="$(eo 120 '{"resolution": "320x200", "warp": "1"}' | grep '^120 steps' || true)"
	nobridge="$(eo 120 '{"renderer": "opengl-hw", "resolution": "320x200", "warp": "1"}' || true)"
	if echo "$nobridge" | grep -q "WARNING: no GPU bridge for the OpenGL renderer (Chimera offered none)" \
		&& [ -n "$softrun" ] && [ "$(echo "$nobridge" | grep '^120 steps')" = "$softrun" ]; then
		pass "engine: opengl-hw with no bridge offered warns and is the software renderer's run"
	else
		bad "engine: opengl-hw without a bridge did not warn, or is not the software renderer's run"
	fi
	gpu="$(eo 120 '{"renderer": "opengl-hw", "resolution": "320x200", "warp": "1"}' --gpu || true)"
	if echo "$gpu" | grep -q "OpenGL on the GPU outside the sandbox"; then
		driver="$(echo "$gpu" | grep -m1 '^chimera gl: ' | sed 's/^chimera gl: //')"
		# A failing check exits nonzero, and under set -e a failing command in an
		# assignment ends the gate there with nothing said (2026-10-09: on an M1,
		# whose GPU the engine reaches, the gate stopped after this leg and never
		# ran the time leg). Its verdict is the PASS lines read below, so a
		# failure is reported there like any other.
		states="$(LD_LIBRARY_PATH="$bundle/dll" python3 "$tests/engine-gpu-states.py" "$bundle/dll/libchimera.so" "$pkg" "$data" 2>/dev/null || true)"
		# the turbo states check again, on this renderer: nothing of the host's
		# GL is in a state (its teeth - the context's id kept in ordinary
		# memory - were watched failing: 8 bytes, g_context)
		# shellcheck disable=SC2086
		if "$bundle/dll/chimera-run" --new-project "$tp/gl.chimeraProject" "$pkg" --movie "$tp/gfz1.txt" \
			--settings '{"warp": "1", "resolution": "320x200", "renderer": "opengl-hw"}' $tfw > "$tp/gl-new.out" 2>&1 \
			&& ( cd "$tp" && "$bundle/dll/chimera-run" --project "$tp/gl.chimeraProject" "$pkg" $tfw \
				--gpu --check-turbo-states 100,300 ) > "$tp/gl-turbo.out" 2>&1 \
			&& grep -aq "OpenGL on the GPU outside the sandbox" "$tp/gl-turbo.out"; then
			pass "engine: opengl-hw: states stored at tics 100 and 300 are the same bytes drawn or not ($(grep -a '^turbo-states: ' "$tp/gl-turbo.out" | sed 's/^turbo-states: //'))"
		else
			bad "engine: opengl-hw: turbo states: $(grep -a '^turbo-states   ' "$tp/gl-turbo.out" | sort -u | head -3 | tr '\n' ' ') (build/gate/turbo/gl-turbo.out)"
		fi
		# Greenflower Zone Act 1 as the OpenGL renderer draws it
		gpushot() {
			rm -f "$root/build/gate/$2.ppm"
			eo 200 "{\"renderer\": \"opengl-hw\", \"resolution\": \"320x200\", \"warp\": \"$1\"}" --gpu --ppm "$root/build/gate/$2.ppm" >/dev/null || true
		}
		gpushot 1 gfz1-opengl
		gpushot 2 gfz2-opengl
		if r="$(picture "$root/build/gate/gfz1-opengl.ppm" opengl)"; then
			pass "engine: opengl-hw draws Greenflower Zone Act 1 ($r)"
		else
			bad "engine: opengl-hw's Greenflower Zone Act 1 is not as recorded: $r (build/gate/gfz1-opengl.ppm)"
		fi
		if r="$(picture "$root/build/gate/gfz2-opengl.ppm" opengl)"; then
			bad "engine teeth: opengl-hw's Act 2 passes as Act 1 - the check cannot fail"
		else
			pass "engine teeth: opengl-hw's Act 2 is not Act 1 ($r)"
		fi
		if echo "$states" | grep -q "^PASS names" && echo "$states" | grep -q "^PASS same"; then
			pass "engine: opengl-hw: the OpenGL renderer's object numbers do not rise over 20 loads, and two loads of one state save the same ($(echo "$states" | grep '^PASS names' | sed 's/^PASS names: //'))"
		else
			bad "engine: opengl-hw: object numbers over 20 loads, or two loads of one state: $(echo "$states" | grep -E '^(PASS|FAIL) (names|same)' | tr '\n' ' ')"
		fi
		if echo "$states" | grep -q "^PASS rewind" && echo "$states" | grep -q "^PASS reopen"; then
			pass "engine: opengl-hw on the GPU ($driver): a rewind and a reopen make the renderer again and draw the straight run ($(echo "$states" | grep '^straight' | sed 's/^straight: //'))"
		else
			bad "engine: opengl-hw on the GPU: $(echo "$states" | grep -E '^(PASS|FAIL)' | tr '\n' ' ')"
		fi
	else
		echo "SKIP engine: opengl-hw on a GPU - this machine gives the engine no GL context"
	fi
fi

# ---- time: the intro (its wipes and in-tic waits), stalled half way
steps=700
base="$(nat intro -n $steps -p 0)"
stalled="$(nat intro -n $steps -p 0 --stall-at 350 --stall-ms 300)"
[ "$base" = "$stalled" ] && pass "time: native: a 300 ms host stall at step 350 changes nothing" \
	|| bad "time: native: the stall changed the run: '$base' != '$stalled'"
bbase="$(box intro -n $steps -p 0)"
bstalled="$(box intro -n $steps -p 0 --stall-at 350 --stall-ms 300)"
[ "$bbase" = "$bstalled" ] && pass "time: sandbox: a 300 ms host stall at step 350 changes nothing" \
	|| bad "time: sandbox: the stall changed the run: '$bbase' != '$bstalled'"
hbase="$(nat intro -n $steps -p 0 --host-clock)"
hstalled="$(nat intro -n $steps -p 0 --host-clock --stall-at 350 --stall-ms 300)"
[ "$hbase" != "$hstalled" ] && pass "time teeth: on the host's clock the same stall changes the run" \
	|| bad "time teeth: the host's clock did not notice the stall either - the leg cannot fail"

[ "$fail" -eq 0 ] && echo "gate: all legs pass" || echo "gate: FAILED"
exit "$fail"
