/* srb2-driver.c - the machine: SRB2's engine started as upstream's main
 * starts it (D_SRB2Main, then what D_SRB2Loop does before its first frame:
 * patches/0001), and stepped a tic at a time.
 *
 * The engine runs on a cothread of its own (libco, miniBox's): a step moves
 * the machine's clock one tic and resumes it, and it runs until it next waits
 * for time. That is either the top of its loop, a pass of D_RunFrame done, or
 * a sleep inside a tic (I_Sleep, platform/i_system.c). SRB2 sleeps there in
 * the loops that draw a frame a tic without running the game: the wipes, the
 * level's title card, the special stage's white, the intro's. So each of those
 * frames is a step of its own, with its own picture, and a step in which no
 * tic command was built is lag: the game read no input.
 *
 * The controller (srb2-input.c) is bound after the start, and its buttons
 * that changed are posted as key events before each step.
 *
 * An exit of the engine - I_Error, a quit - does not end a process: it halts
 * the machine where it stands. The engine's cothread is never resumed again,
 * and the machine keeps answering, silent and still, with I_Error's message
 * kept. */
#include <stddef.h>
#include <stdio.h>
#include <string.h>

#include <libco.h>

#include "doomdef.h"
#include "d_main.h"
#include "m_argv.h"
#include "doomstat.h"
#include "netcode/d_clisrv.h"
#include "command.h"
#include "g_game.h"
#include "p_local.h"
#include "r_main.h"
#include "p_tick.h"
#include "m_random.h"
#include "m_cond.h"
#include "r_skins.h"
#include "m_menu.h"

#include "chimera-platform.h"
#include "srb2-driver.h"
#include "srb2-input.h"
#include "srb2-world.h"

/* the engine's stack: its BSP walk, Lua and the netcode nest deep */
#define ENGINE_STACK (16u << 20)

static cothread_t g_host, g_engine;
static int g_started;
static int g_halted;
static int g_input_read;
static char g_error[1024];

static void to_host(void) { co_switch(g_host); }
static void unlocks(void);

static void engine_main(void)
{
	D_SRB2Main();
	D_SRB2LoopSetup();
	g_started = 1;
	for (;;)
	{
		to_host();
		D_RunFrame();
	}
}

void chimera_exit(int rc, const char *msg)
{
	if (msg)
	{
		snprintf(g_error, sizeof g_error, "%s", msg);
		fprintf(stderr, "srb2: I_Error: %s\n", msg);
	}
	else
		fprintf(stderr, "srb2: quit (%d)\n", rc);
	g_halted = 1;
	/* on the engine's cothread (where every exit comes from): leave it for
	 * good; elsewhere there is nowhere to go */
	for (;;)
	{
		if (g_engine && co_active() == g_engine)
			to_host();
	}
}

/* the engine waits for time inside a tic: the step ends here */
void chimera_wait(void)
{
	if (g_engine && co_active() == g_engine)
		to_host();
}

void chimera_input_read(void) { g_input_read = 1; }

int srb2_start(int argc, char **argv)
{
	myargc = argc;
	myargv = argv;
	g_host = co_active();
	g_engine = co_create(ENGINE_STACK, engine_main);
	if (!g_engine)
	{
		snprintf(g_error, sizeof g_error, "error.no_memory_for_the_engine_s_stack");
		g_halted = 1;
		return -1;
	}
	/* the start runs to the loop; were it to wait for time, time passes */
	for (;;)
	{
		co_switch(g_engine);
		if (g_started || g_halted)
			break;
		chimera_clock_step();
	}
	if (g_halted)
		return -1;
	srb2_input_bind();
	unlocks();
	return 0;
}

/* ---- the unlocks a project starts with (its settings): set in the game data
 * the game has loaded, client's and server's, before every step - so a
 * reload of it (an add-on's own game data, dehacked.c) keeps them. The
 * game's own updates only ever unlock, so nothing takes them back. */
static int g_unlock_modes, g_unlock_skins, g_unlock_all;

void srb2_set_unlocks(int modes, int skins, int all, int maps)
{
	g_unlock_modes = modes;
	g_unlock_skins = skins;
	g_unlock_all = all;
	/* the menu's own check, not the game data (patches/0006) */
	menu_allmapsavailable = maps ? true : false;
}

static void apply_unlocks(gamedata_t *d)
{
	if (!d)
		return;
	for (int i = 0; i < MAXUNLOCKABLES; i++)
	{
		const INT16 t = unlockables[i].type;
		if (g_unlock_all
			|| (g_unlock_modes && (t == SECRET_RECORDATTACK || t == SECRET_NIGHTSMODE))
			|| (g_unlock_skins && t == SECRET_SKIN))
			d->unlocked[i] = true;
	}
}

static void unlocks(void)
{
	if (!g_unlock_modes && !g_unlock_skins && !g_unlock_all)
		return;
	apply_unlocks(clientGamedata);
	apply_unlocks(serverGamedata);
}

/* what is unlocked, for the native reference's diagnostics */
const char *chimera_unlocks_summary(void)
{
	static char out[128];
	int ra = 0, nights = 0, skins = 0, skinsall = 0, n = 0, all = 0;
	for (int i = 0; i < MAXUNLOCKABLES; i++)
	{
		const INT16 t = unlockables[i].type;
		const int u = clientGamedata && clientGamedata->unlocked[i];
		if (!unlockables[i].name[0])
			continue;
		all++;
		n += u;
		ra |= t == SECRET_RECORDATTACK && u;
		nights |= t == SECRET_NIGHTSMODE && u;
		if (t == SECRET_SKIN)
		{
			skinsall++;
			skins += u;
		}
	}
	/* the maps Record Attack offers: m_menu.c's list mode (an enum private to
	 * it, LLM_RECORDATTACK 2) set for the count, then put back */
	extern int levellistmode;
	const int mode = levellistmode;
	int ramaps = 0;
	levellistmode = 2;
	for (int i = 0; i < NUMMAPS; i++)
		ramaps += M_CanShowLevelInList(i, -1) ? 1 : 0;
	levellistmode = mode;
	snprintf(out, sizeof out, "recordattack %d nights %d skins %d/%d all %d/%d ramaps %d", ra, nights, skins, skinsall, n, all, ramaps);
	return out;
}

/* the player's skin, for the native reference's diagnostics */
const char *chimera_player_skin(void)
{
	return gamestate == GS_LEVEL && playeringame[consoleplayer] ? skins[players[consoleplayer].skin]->name : "(none)";
}

/* ---- the Game State domain (Chimera's docs/game-cores.md, "Properties"): a
 * copy of what a TASer watches, made after every step - the player's object
 * (its position, momentum and angle), the thrust its input added to the
 * momentum this tic and its length, the speed the game reckons, the
 * powers' timers, what a conveyor or a moving platform adds to the player's
 * momentum, the spindash's charge, Metal Sonic's dash mode, and the boss. Read-only: the game would overwrite a poke on its next tic.
 * In the machine's memory, so a savestate carries it. */
struct game_state
{
	INT32 tic;            /* 0: gametic */
	INT32 level_time;     /* 4: leveltime */
	INT32 game_state;     /* 8: gamestate */
	INT32 map;            /* 12: gamemap */
	UINT8 in_level;       /* 16: the player has an object in a level */
	UINT8 pad[3];
	INT32 x, y, z;        /* 20: fixed point, 16.16 */
	INT32 momx, momy, momz; /* 32 */
	UINT32 angle;         /* 44: the object's angle, 2^32 a turn */
	INT32 speed;          /* 48: player->speed, 16.16 */
	UINT16 shoes;         /* 52: pw_sneakers, tics left */
	UINT16 invincibility; /* 54: pw_invulnerability */
	UINT16 space;         /* 56: pw_spacetime */
	UINT16 air;           /* 58: pw_underwater */
	INT32 cmomx, cmomy;   /* 60: player->cmomx/cmomy: a conveyor's or a platform's, 16.16 */
	INT32 pmomz;          /* 68: mo->pmomz: the moving floor's, 16.16 */
	INT32 dashspeed;      /* 72: the spindash's charge, 16.16 */
	INT32 mindash, maxdash; /* 76: the character's least and most charge */
	UINT32 pflags;        /* 84: player->pflags */
	UINT8 boss_active;    /* 88: a boss is in the level */
	UINT8 boss_flashing;  /* 89: it is flashing from a hit (MF2_FRET) */
	UINT8 pad2[2];
	INT32 boss_health;    /* 92: its health */
	INT32 boss_max_health; /* 96: its type's spawnhealth */
	UINT32 dashmode;      /* 100: player->dashmode, tics */
	INT32 normalspeed;    /* 104: player->normalspeed, 16.16 */
	INT32 floorz, ceilingz; /* 108: mo->floorz/ceilingz, the sector's floor and ceiling under the player, 16.16 */
	INT32 thrustx, thrusty; /* 116: the thrust the player's input added to the momentum this tic (patch 0010: chimera_thrustx/y), 16.16 */
	INT32 thrust;          /* 124: their length (R_PointToDist2), 16.16 */
};

static struct game_state g_state;

/* the thrust P_3dMovement added this tic, a player each (patch 0010) */
extern fixed_t chimera_thrustx[MAXPLAYERS], chimera_thrusty[MAXPLAYERS];

static void update_game_state(void)
{
	memset(&g_state, 0, sizeof g_state);
	g_state.tic = (INT32)gametic;
	g_state.level_time = (INT32)leveltime;
	g_state.game_state = (INT32)gamestate;
	g_state.map = (INT32)gamemap;
	const player_t *p = &players[consoleplayer];
	const mobj_t *mo = gamestate == GS_LEVEL && playeringame[consoleplayer] ? p->mo : NULL;
	if (!mo)
		return;
	g_state.in_level = 1;
	g_state.x = mo->x;
	g_state.y = mo->y;
	g_state.z = mo->z;
	g_state.momx = mo->momx;
	g_state.momy = mo->momy;
	g_state.momz = mo->momz;
	g_state.angle = mo->angle;
	g_state.speed = p->speed;
	g_state.shoes = p->powers[pw_sneakers];
	g_state.invincibility = p->powers[pw_invulnerability];
	g_state.space = p->powers[pw_spacetime];
	g_state.air = p->powers[pw_underwater];
	g_state.cmomx = p->cmomx;
	g_state.cmomy = p->cmomy;
	g_state.pmomz = mo->pmomz;
	g_state.dashspeed = p->dashspeed;
	g_state.mindash = p->mindash;
	g_state.maxdash = p->maxdash;
	g_state.pflags = (UINT32)p->pflags;
	g_state.dashmode = (UINT32)p->dashmode;
	g_state.normalspeed = p->normalspeed;
	g_state.floorz = mo->floorz;
	g_state.ceilingz = mo->ceilingz;
	g_state.thrustx = chimera_thrustx[consoleplayer];
	g_state.thrusty = chimera_thrusty[consoleplayer];
	g_state.thrust = R_PointToDist2(0, 0, g_state.thrustx, g_state.thrusty);

	/* the boss as the SRB2 TAS build finds it (P_GetBossInfo): the first
	 * object with MF_BOSS among the thinkers */
	for (thinker_t *th = thlist[THINK_MOBJ].next; th && th != &thlist[THINK_MOBJ]; th = th->next)
	{
		if (th->function == (actionf_p1)P_RemoveThinkerDelayed)
			continue;
		const mobj_t *b = (const mobj_t *)th;
		if (!(b->flags & MF_BOSS))
			continue;
		g_state.boss_active = 1;
		g_state.boss_flashing = (b->flags2 & MF2_FRET) != 0;
		g_state.boss_health = b->health;
		g_state.boss_max_health = b->info->spawnhealth;
		break;
	}
}

/* Game State first, then the Objects and Level areas (srb2-world.c) */
int srb2_domain_count(void) { return 1 + SRB2_WORLD_DOMAINS; }
const char *srb2_domain_name(int i) { return i == 0 ? "Game State" : srb2_world_domain_name(i - 1); }
UINT8 *srb2_domain_ptr(int i) { return i == 0 ? (UINT8 *)&g_state : srb2_world_domain_ptr(i - 1); }
long long srb2_domain_size(int i) { return i == 0 ? (long long)sizeof g_state : srb2_world_domain_size(i - 1); }

/* the property table: what the Game State block holds, by name */
const char *srb2_game_properties(void)
{
	static char json[65536];
	if (json[0])
		return json;
	int n = 0, first = 1;
#define P(...) n += snprintf(json + n, sizeof json - (size_t)n, __VA_ARGS__)
#define GS(name, field, type, group, desc) \
	P("%s    { \"name\": \"%s\", \"domain\": \"Game State\", \"offset\": %d, \"type\": \"%s\", \"group\": \"%s\", " \
	  "\"writable\": false, \"description\": \"%s\" }", first ? "" : ",\n", \
	  name, (int)offsetof(struct game_state, field), type, group, desc), first = 0
	P("{\n  \"properties\": [\n");
	GS("Game.Tic", tic, "s32", "Game", "property.game_tic");
	GS("Game.Level Time", level_time, "s32", "Game", "property.game_level_time");
	GS("Game.State", game_state, "s32", "Game", "property.game_state");
	GS("Game.Map", map, "s32", "Game", "property.game_map");
	GS("Player.In Level", in_level, "bool", "Player", "property.player_in_level");
	GS("Player.X", x, "s32", "Player", "property.player_x");
	GS("Player.Y", y, "s32", "Player", "property.player_y");
	GS("Player.Z", z, "s32", "Player", "property.player_z");
	GS("Player.Floor Z", floorz, "s32", "Player", "property.player_floor_z");
	GS("Player.Ceiling Z", ceilingz, "s32", "Player", "property.player_ceiling_z");
	GS("Player.Momentum X", momx, "s32", "Player", "property.player_momentum_x");
	GS("Player.Momentum Y", momy, "s32", "Player", "property.player_momentum_y");
	GS("Player.Momentum Z", momz, "s32", "Player", "property.player_momentum_z");
	GS("Player.Thrust", thrust, "s32", "Player", "property.player_thrust");
	GS("Player.Thrust X", thrustx, "s32", "Player", "property.player_thrust_x");
	GS("Player.Thrust Y", thrusty, "s32", "Player", "property.player_thrust_y");
	GS("Player.Angle", angle, "u32", "Player", "property.player_angle");
	GS("Player.Speed", speed, "s32", "Player", "property.player_speed");
	GS("Timers.Speed Shoes", shoes, "u16", "Timers", "property.timers_speed_shoes");
	GS("Timers.Invincibility", invincibility, "u16", "Timers", "property.timers_invincibility");
	GS("Timers.Space", space, "u16", "Timers", "property.timers_space");
	GS("Timers.Air", air, "u16", "Timers", "property.timers_air");
	GS("Player.Conveyor Momentum X", cmomx, "s32", "Player", "property.player_conveyor_momentum_x");
	GS("Player.Conveyor Momentum Y", cmomy, "s32", "Player", "property.player_conveyor_momentum_y");
	GS("Player.Platform Momentum Z", pmomz, "s32", "Player", "property.player_platform_momentum_z");
	GS("Player.Dash Speed", dashspeed, "s32", "Player", "property.player_dash_speed");
	GS("Player.Min Dash", mindash, "s32", "Player", "property.player_min_dash");
	GS("Player.Max Dash", maxdash, "s32", "Player", "property.player_max_dash");
	GS("Player.Flags", pflags, "u32", "Player", "property.player_flags");
	P(",\n    { \"name\": \"Player.Charging Spindash\", \"domain\": \"Game State\", \"offset\": %d, \"type\": \"u32\", "
	  "\"bit\": %d, \"bits\": 1, \"group\": \"Player\", \"writable\": false, "
	  "\"description\": \"property.player_charging_spindash\" }",
	  (int)offsetof(struct game_state, pflags), __builtin_ctz((unsigned)PF_STARTDASH));
	GS("Player.Dashmode", dashmode, "u32", "Player", "property.player_dashmode");
	GS("Player.Normal Speed", normalspeed, "s32", "Player", "property.player_normal_speed");
	GS("Boss.Active", boss_active, "bool", "Boss", "property.boss_active");
	GS("Boss.Health", boss_health, "s32", "Boss", "property.boss_health");
	GS("Boss.Max Health", boss_max_health, "s32", "Boss", "property.boss_max_health");
	GS("Boss.Flashing", boss_flashing, "bool", "Boss", "property.boss_flashing");
	srb2_world_properties(json, sizeof json, &n);
	P("\n  ]\n}\n");
#undef GS
#undef P
	return json;
}

void srb2_frame(void)
{
	g_input_read = 0;
	if (g_halted)
		return;
	unlocks();
	chimera_gl_step();
	chimera_clock_step();
	srb2_input_post();
	co_switch(g_engine);
	srb2_ghosts_step();
	update_game_state();
	srb2_world_update();
}

int srb2_halted(void) { return g_halted; }
const char *srb2_error(void) { return g_error; }
int srb2_input_was_read(void) { return g_input_read; }
unsigned srb2_gametic(void) { return (unsigned)gametic; }

/* an engine option's value by name, for the native reference's diagnostics */
const char *chimera_cvar_string(const char *name)
{
	consvar_t *v = CV_FindVar(name);
	return v ? v->string : "(none)";
}

/* ---- the game's state, as a digest: what the game IS, apart from how it is
 * drawn or heard - the tic, the level's time, the RNG, the game state and map,
 * the player, the camera (the tic command is built from it), and every object
 * in the level. The same at every resolution (the gate's resolution leg). */
static UINT64 g_digest;
static void mix(const void *p, size_t n)
{
	const UINT8 *b = p;
	for (size_t i = 0; i < n; i++)
		g_digest = (g_digest ^ b[i]) * 0x100000001b3ull;
}
#define MIX(v) do { __typeof__(v) mix_v = (v); mix(&mix_v, sizeof mix_v); } while (0)

UINT64 chimera_state_digest(void)
{
	g_digest = 0xcbf29ce484222325ull;
	MIX(gametic);
	MIX(leveltime);
	MIX(P_GetRandSeed());
	MIX(gamestate);
	MIX(gamemap);
	const player_t *p = &players[consoleplayer];
	MIX(p->rings);
	MIX(p->score);
	MIX(p->lives);
	MIX(p->pflags);
	MIX(p->speed);
	MIX(p->playerstate);
	MIX(camera.x);
	MIX(camera.y);
	MIX(camera.z);
	MIX(camera.angle);
	MIX(camera.aiming);
	if (gamestate == GS_LEVEL)
	{
		for (thinker_t *th = thlist[THINK_MOBJ].next; th && th != &thlist[THINK_MOBJ]; th = th->next)
		{
			if (th->function == (actionf_p1)P_RemoveThinkerDelayed)
				continue;
			const mobj_t *mo = (const mobj_t *)th;
			MIX(mo->x);
			MIX(mo->y);
			MIX(mo->z);
			MIX(mo->momx);
			MIX(mo->momy);
			MIX(mo->momz);
			MIX(mo->angle);
			MIX(mo->type);
			MIX(mo->health);
			MIX((INT32)(mo->state ? mo->state - states : -1));
		}
	}
	return g_digest;
}
