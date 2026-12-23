# chimera-core-srb2

A third-party [Chimera](https://github.com/ToolAssisted-run/chimera) game core for [Sonic Robo Blast 2](https://srb2.org/) v2.2.15. This core facilitates tool-assisted speedrunning of Sonic Robo Blast 2 (including mods) with the benefits of the Chimera TAS frontend, such as a simplified setup process, cross-platform support, an easily accessible game state with a lua-based TAS info overlay, the TAStudio input editor, and persistent savestates.

> [!NOTE]
> chimera-core-srb2 was primarily written using AI assistance. [libTAS](https://github.com/clementgallet/libTAS) is a viable alternative to this core.

## Usage

chimera-core-srb2 supports Windows, macOS, and Linux, on both the x86_64 and aarch64 architectures. To use it, download the latest Chimera core package from the [Releases](https://github.com/P-AS/chimera-core-srb2/releases) page for your CPU's architecture. Place the file in Chimera's `Cores` directory. You can access this folder from Chimera by clicking Tools --> Core Manager... --> Open cores folder.

If you are running Windows or Linux, you most likely want to download the x86_64 Chimera core package, while on macOS you most likely want to download the aarch64 Chimera core package.

A copy of Sonic Robo Blast 2 v2.2.15's srb2.pk3, zones.pk3, characters.pk3 and music.pk3 asset files are required to be loaded as firmware for the core to function.

The bundled TAS info overlay lua script can be loaded in Chimera from Tools --> Lua Console --> Script --> Open Script.

## Building

Building is for Linux (CI uses Ubuntu). The core is built with miniBox, the sandbox Chimera runs cores in, from a
Chimera checkout (`git clone --recursive https://github.com/ToolAssisted-run/chimera.git`). Build miniBox first,
with its C++ guest toolchain (GME and libopenmpt are C++):

```
mb=<a Chimera checkout>/extern/chimera-common-minibox
meson setup "$mb/build/meson-linux" "$mb" && meson compile -C "$mb/build/meson-linux"
ninja -C "$mb/build/meson-linux" source/guest/emulibc.c.o
meson setup "$mb/build/meson-cpp" "$mb" -Dguest_cpp=true && meson compile -C "$mb/build/meson-cpp"
ninja -C "$mb/build/meson-cpp" libstdcxx-installed.stamp source/guest/emulibc.c.o source/guest/cxxglue.c.o
```

Then the core:

```
git submodule update --init --recursive
export MINIBOX_DIR=<a Chimera checkout>/extern/chimera-common-minibox
make -C waterbox -f native.mk -j$(nproc)    # the native test programs: build/native/
make -C waterbox -f guest.mk -j$(nproc)     # the core: build/guest/core.wbx
```

The makefiles apply the patches in `patches/` to `extern/SRB2` and `extern/openmpt` on the first build.

### Packaging

```
waterbox/build-package.sh [-o <folder>]
```

This builds the core if needed and writes the package, `srb2.chimeraCore`, into `<folder>`, or into
`build/package/` without `-o`. Put that file in Chimera's `Cores` folder to use it.

## Settings

Chimera shows these as the core's options (they are declared in `waterbox/waterbox.config`). Each is one of SRB2's
own options, given to the game when it starts.

| Setting | Default | Choices and notes |
|---|---|---|
| Play Style | Manual | Strafe, Manual, Automatic, Old Analog |
| Camera Speed | 1.0 | |
| Camera Distance | 192 | |
| Camera Height | 40 | |
| Field of View | 90 | 60 to 179. Changes only the picture. Leave it at 90 for normal levels; 120 is recommended for NiGHTS levels |
| Score/Time/Rings | Mania | Classic, Centiseconds, Mania, Tics |
| Flip Camera with Gravity | Yes | |
| Automatic Braking | On | |
| Music Preference | Digital | Digital: the recorded songs. MIDI: the game's MIDI songs on six emulated Sega Genesis/Mega Drive YM2612 sound chips (MAME's), as upstream's Windows builds play them. Changes only the sound |
| Tutorial Prompt | Off | |
| Unlock Record Attack/NiGHTS Mode/Marathon Run | Off | |
| Unlock All Characters | Off | |
| Unlock All Maps in Record Attack and NiGHTS Mode | Off | |
| Unlock All Secrets | Off | |
| Resolution | 1280x800 | SRB2's video modes, plus 2560x1440 and 3840x2160, shown with square pixels. The game plays the same at every one |
| Renderer | software | software, or opengl-hw: SRB2's OpenGL renderer on this computer's graphics card through Chimera's GPU bridge. opengl-hw is fast, but its picture depends on the graphics driver. It needs a Chimera that can give a core OpenGL's compatibility profile (added 2026-12-08). Where Chimera has no GPU bridge, or is older than that, it draws in software, which plays differently, and the log warns. The renderer is part of the game, so a movie must be played back with the renderer it was made with |
| OpenGL Shaders | On | Changes only the picture |
| Start Map | (empty) | A map number to start in. Empty: the intro and the title screen |
| Start Map Character | (empty) | A character's skin name, for example knuckles. Empty: Sonic |
| Ghosts: Best Time | Show | Hide, Show (the character you play), Show All (every character). The Record Attack and NiGHTS Mode menus' ghost option |
| Ghosts: Best Score | Show | Hide, Show, Show All |
| Ghosts: Best Rings | Show | Hide, Show, Show All. Record Attack only |
| Ghosts: Last | Show | Hide, Show, Show All |
| Ghosts: Guest | Show | Hide, Show |
| Ghosts outside Record Attack | Off | Shows ghosts in normal play too. See "Ghosts" below |
| Record Ghosts | Off | Records every level played outside Record Attack as a ghost. See "Ghosts" below |

## Ghosts

A ghost is a recorded run of a level, drawn as a see-through player that moves the way the recording did, so
you can race against it while making a TAS. Ghosts change only the picture: the game plays exactly the same with
or without them, so a movie made with ghosts shown plays back the same without them.

- **Showing ghosts.** Put replay files (`.lmp`) into a project's Ghosts when setting it up, as many as you like.
  Each is shown on the map it was recorded on (a ghost recorded on another version of the map is skipped, and
  the log says so), in Record Attack and NiGHTS Mode, and in normal play with Ghosts outside Record Attack on.
- **Record Attack's own names.** SRB2 keeps Record Attack's replays in a folder named after the game data:
  `replay/main/` for the game itself, and another name (for example `replay/mymod/`) when an add-on brings its
  own game data. You never need to know which: a file in Ghosts named the way Record Attack names its replays
  (`MAP01-sonic-time-best.lmp`, `MAP01-sonic-score-best.lmp`, `MAP01-sonic-rings-best.lmp`,
  `MAP01-sonic-last.lmp`, `MAP01-guest.lmp`) is found in whichever folder the game uses, so the five ghost
  settings and Record Attack's Replay menu see it. Any other file name is always shown.
- **Recording ghosts.** With Record Ghosts on, every attempt at a level outside Record Attack and NiGHTS Mode is
  recorded as `ghosts/<number>-<map>-<character>.lmp`, for example `ghosts/001-MAP01-sonic.lmp`. Record Attack
  and NiGHTS Mode record their own replays as usual (`replay/<folder>/...`). Recording does not change the game.
- **Exporting ghosts.** Game > Export Save Data writes every recorded ghost, Record Attack's replays, and the
  level being played as far as it went (a movie that ends at the goal does not need to play on into the score
  tally). Unzip the export and put a ghost file into another project's Ghosts to race against it.

## Inputs

The buttons are SRB2's default keyboard keys, pressed as keys, so the menus and play work as on a keyboard. Enter and
Escape are the menus' keys, and also answer a prompt's yes and no. The ring-slinger controls are included, but not
the number row's weapon slots: Weapon Next and Weapon Prev reach every weapon.

### Digital

| Input | TAStudio header |
|---|---|
| Forward | `^` |
| Backward | `v` |
| Strafe Left | `<` |
| Strafe Right | `>` |
| Turn Left | `{` |
| Turn Right | `}` |
| Look Up | `U` |
| Look Down | `D` |
| Jump | `J` |
| Spin | `S` |
| Fire | `F` |
| Fire Normal | `N` |
| Toss Flag | `G` |
| Center View | `C` |
| Reset Camera | `R` |
| Camera Toggle | `T` |
| Weapon Next | `+` |
| Weapon Prev | `-` |
| Custom 1 | `1` |
| Custom 2 | `2` |
| Custom 3 | `3` |
| Pause | `P` |
| Enter | `E` |
| Escape | `e` |

### Analog

The axes set exact values, and the game treats them as its own devices: Forward Move and Side Move as a stick, Turn and
Aim as a mouse. So its own rules hold for them, and they cannot do what no player could:

- **Forward Move and Side Move** (-50 to 50) count only while their buttons are not held. When the character moves forward
  or back and strafes in the same tic, the game keeps the pair inside a circle of radius 50: 50 forward and 50 to the side
  become 35 and 35, as a player pressing both keys would get. Pairs close to the edge of the circle can lose 1. In 2D
  levels and while sliding, where SRB2 gives full input on both axes, nothing is limited but the 50.
- **Turn** (-32768 to 32767, 65536 is a full turn) turns the camera. While the player slides in a water current (the water
  slides of Deep Sea Zone, for example) it moves him sideways instead, as SRB2 makes the mouse do there: 80 on Turn is 20
  on Side Move, up to 50.
- **Aim** (-32768 to 32767) is the pitch to look at, as with the mouse while Toggle Mouselook is held. Center View levels
  it. At 0 the game's own look is left alone.

| Input | TAStudio header |
|---|---|
| Forward Move | Fwd |
| Side Move | Side |
| Turn | Turn |
| Aim | Aim |

## Game State and the TAS info overlay

### Game State

The core has one memory area, `Game State`, with a table naming its fields, so RAM Watch (Watches > Add Game
Properties), RAM Search and Lua's `game.get` see them by name. The core copies them from the game after every step,
and they are read-only. Positions, floor and ceiling heights, momentum, speed and the spindash values are 16.16 fixed point: 65536 is one unit.

| Property | What it is |
|---|---|
| `Game.Tic` | The game's tic counter (a tic is a 35th of a second) |
| `Game.Level Time` | Tics since the level started |
| `Game.State` | SRB2's game state (level, intermission, title screen and so on) |
| `Game.Map` | The current map number |
| `Player.In Level` | Whether the player is in a level. Out of a level the player's fields are 0 |
| `Player.X / Y / Z` | Position |
| `Player.Floor Z / Ceiling Z` | The height of the floor below the player and the ceiling above them (SRB2's `floorz`/`ceilingz`) |
| `Player.Momentum X / Y / Z` | Momentum |
| `Player.Thrust` | The length of `Thrust X` and `Thrust Y` together: how hard the controls pushed this tic, in any direction |
| `Player.Thrust X / Y` | How much the controls added to the momentum this tic, before the game limits the speed and applies friction (0 on a tic with no push) |
| `Player.Conveyor Momentum X / Y` | What a conveyor or a moving platform adds to the momentum (SRB2's `cmomx`/`cmomy`) |
| `Player.Platform Momentum Z` | The moving floor's vertical momentum (SRB2's `pmomz`) |
| `Player.Speed` | Speed, the game's own `player->speed` |
| `Player.Angle` | The direction the player faces: 2^32 is one full turn |
| `Player.Dash Speed` | The spindash's charge |
| `Player.Min Dash / Max Dash` | The spindash's lowest and highest charge |
| `Player.Flags` | The player's flags (SRB2's `pflags`) |
| `Player.Charging Spindash` | Whether a spindash is charging (the `PF_STARTDASH` flag) |
| `Player.Dashmode` | Metal Sonic's dash mode counter |
| `Player.Normal Speed` | The top speed, which dash mode raises |
| `Boss.Active` | Whether there is a boss: the first object with `MF_BOSS` |
| `Boss.Health` | The boss's health |
| `Boss.Max Health` | Its type's starting health |
| `Boss.Flashing` | Whether it is flashing after a hit (`MF2_FRET`) |
| `Timers.Speed Shoes` | Tics left of speed shoes |
| `Timers.Invincibility` | Tics left of invincibility |
| `Timers.Space` | Tics left before drowning in space |
| `Timers.Air` | Tics left before drowning underwater |

### Objects and Level

Two more read-only memory areas say what is in the level and how it is laid out, also copied after every step.
Positions and heights are 16.16 fixed point. A name ending in a number in brackets is one entry of a list,
counted from 0: `Object.X[12]`.

| Property | What it is |
|---|---|
| `Objects.Count / Total / End` | Objects listed, objects in the level, and one past the highest slot in use |
| `Object.ID[n]` | The number of the object in slot n, never given to another object; 0 for an empty slot. An object keeps its slot as long as it lives |
| `Object.Type / Thing Number` | The object's type as SRB2 numbers it, and the type's number in a map editor (the RoboFish is 102) |
| `Object.X / Y / Z`, `Momentum X / Y / Z`, `Angle` | Where it is, how it moves and which way it faces |
| `Object.Radius / Height / Floor Z / Ceiling Z` | Its size, and the floor and ceiling at it |
| `Object.Health / Flags / Flags 2 / Extra Flags / State` | Its health, flag bits and current state |
| `Level.Map / Sectors / Lines / 3D Floors` | The map and how many of each it has (0 out of a level) |
| `Sector.Floor Z / Ceiling Z / Tag / Special Flags / Damage Type / Light` | A sector, as it is now: moving floors move here |
| `Sector.Floor Sloped / Floor Slope ...`, and the same for `Ceiling` | A slope: a point on it, the direction it rises and how far per unit |
| `Line.X1 / Y1 / X2 / Y2 / Front Sector / Back Sector / Flags / Special / Tag` | A line and the sectors on its two sides (-1 for none) |
| `3D Floor.Sector / Control Sector / Top Z / Bottom Z / Flags / Line` | A floor in mid-air, water and the like, and the sector it stands in |

There is room for 8192 objects, 16384 sectors, 65536 lines and 16384 3D floors.

`lua/mapview.lua` draws the level from above in a window of its own, around the player, with the floor heights
and the objects; the keys = and - zoom. Open it from Chimera's Lua Console (Tools > Lua Console).

### TAS info overlay

`lua/tasinfo.lua` (also attached to every nightly release, beside the package) draws these values in the
bottom right corner of the game, clear of Chimera's own display. Open it in Tools > Lua Console with an SRB2
project loaded.

| Shows | Notes |
|---|---|
| Speed |  |
| Angle | In hex and in degrees (to 4 decimal places), each on its own line |
| Position and momentum | Position includes the floor and ceiling heights, under Z |
| Conveyor and platform momentum | Only while not 0 |
| Spindash revs | Only while charging. SRB2 has no separate revs: a spindash charges 1.0 of speed a tic while Spin is held, from Min Dash to Max Dash (Sonic: 15 to 70), so the overlay counts a rev a tic, as revs so far / revs to full charge |
| Metal Sonic's dash mode | Only while not 0, and its speed at 108 |
| The four timers | In tics and seconds, only while not 0 |
| Boss health and flashing | While a boss is in the level: health left / health at the start |

## Licence

GPL-2.0, as SRB2 is (`LICENSE`). zlib and libpng are compiled from the copies in SRB2's `libs/`, under their
own licences; libco (miniBox's `extern/libco`) is public domain; libogg and libvorbis (`extern/ogg`,
`extern/vorbis`) are BSD-3-Clause; Game_Music_Emu (`extern/gme`) is LGPL-2.1-or-later (its Nuked YM2612 too); libopenmpt (`extern/openmpt`) is
BSD-3-Clause. The MIDI player (`waterbox/platform/midi_fm.cpp`) is the core's own, GPL-2.0, because libOPNMIDI's
player is GPL-3.0-or-later and cannot be part of a GPL-2.0 program; it is built on the parts of libOPNMIDI
(`extern/opnmidi`) whose terms allow it: its MIDI sequencer, WOPN bank loader, XG bank and volume and frequency
models (MIT), its chip interface (LGPL-2.1-or-later) and MAME's YM2612 (GPL-2.0-or-later). Sonic the Hedgehog and related characters are trademarks of SEGA; this repository carries
none of the game's data.
