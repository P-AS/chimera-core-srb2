/* srb2-input.c - the controller: SRB2's own keyboard, and axes for what a key
 * cannot say exactly.
 *
 * The buttons are the game's controls in its default keyboard scheme (the
 * "FPS" one, gamecontroldefault[gcs_fps]: WASD, the arrows, Space, Shift...),
 * and pressing one is pressing its key: a key event goes to the engine
 * (D_PostEvent) when a button changes, so the menus, the title screen and the
 * game all read it as they read a keyboard, and the game builds its tic
 * command from the held keys with all its own logic (accelerative turning, the
 * Simple control style's camera). Enter and Escape are the menus' own keys,
 * and a prompt's too (Enter or Space is yes, Escape no).
 *
 * The names here are waterbox.config's "buttons", in the same order; each
 * button's letter in a movie's text and TAStudio's column is that file's
 * "mnemonics", and each axis's column header its "header". The ring-slinger
 * controls are in, but for the number row's weapon slots (Weapon 1-7, commented
 * below): Weapon Next and Prev reach every weapon, and seven more buttons would
 * crowd the UI.
 * The bindings are forced to that scheme at start (srb2_input_bind), so no
 * configuration can change what a button means.
 *
 * The axes go to the game through upstream's seam for an external driver
 * (I_BaseTiccmd, the command G_BuildTiccmd starts from). The game would add
 * them to its finished command, past its own rules, so patches/0004 takes them
 * out of it and hands them in where the game reads its devices: Forward Move
 * and Side Move as one more stick, Turn and Aim as one more mouse. Whatever the
 * game does with those then holds for the axes too.
 *   Forward Move, Side Move  -50..50 (MAXPLMOVE), as a key's full press is
 *                            50. An axis counts only while its keys are not
 *                            held (Forward/Backward, Strafe Left/Right).
 *                            Moving and strafing at once, the game keeps the
 *                            pair inside its circle of radius 50 (50 and 50
 *                            become 35 and 35)
 *   Turn                     an angle delta, -32768..32767 (1/65536 turn),
 *                            added to what the turn keys give; positive
 *                            turns right (the command's angleturn negated).
 *                            While the player slides in a water current the
 *                            game's mouse moves him sideways instead, and so
 *                            does this
 *   Aim                      the look pitch, as the command's aiming (angle >>
 *                            16) negated: positive looks down, as a stick's
 *                            Y; clipped as the game clips it. It looks as the
 *                            mouse does with Toggle Mouselook held; 0 leaves
 *                            the game's own look
 */
#include <string.h>

#include "doomdef.h"
#include "g_game.h"
#include "d_event.h"
#include "d_main.h"
#include "d_ticcmd.h"
#include "g_input.h"
#include "keys.h"

#define SRB2_INPUT_TICCMD
#include "srb2-input.h"

static const struct srb2_button g_buttons[] = {
	{ "Forward", GC_FORWARD, 'w' },
	{ "Backward", GC_BACKWARD, 's' },
	{ "Strafe Left", GC_STRAFELEFT, 'a' },
	{ "Strafe Right", GC_STRAFERIGHT, 'd' },
	{ "Turn Left", GC_TURNLEFT, KEY_LEFTARROW },
	{ "Turn Right", GC_TURNRIGHT, KEY_RIGHTARROW },
	{ "Look Up", GC_LOOKUP, KEY_UPARROW },
	{ "Look Down", GC_LOOKDOWN, KEY_DOWNARROW },
	{ "Jump", GC_JUMP, KEY_SPACE },
	{ "Spin", GC_SPIN, KEY_LSHIFT },
	/* the ring-slinger controls (match, CTF; user-asked again 2026-10-11) */
	{ "Fire", GC_FIRE, KEY_RCTRL },
	{ "Fire Normal", GC_FIRENORMAL, KEY_RALT },
	{ "Toss Flag", GC_TOSSFLAG, '\'' },
	{ "Center View", GC_CENTERVIEW, KEY_LCTRL },
	{ "Reset Camera", GC_CAMRESET, 'r' },
	{ "Camera Toggle", GC_CAMTOGGLE, 'v' },
	{ "Weapon Next", GC_WEAPONNEXT, KEY_MOUSEWHEELUP },
	{ "Weapon Prev", GC_WEAPONPREV, KEY_MOUSEWHEELDOWN },
	/* the weapon slots: left out, to keep the UI uncrowded (user-decided
	 * 2026-10-11); Weapon Next and Prev reach them all
	{ "Weapon 1", GC_WEPSLOT1, '1' },
	{ "Weapon 2", GC_WEPSLOT2, '2' },
	{ "Weapon 3", GC_WEPSLOT3, '3' },
	{ "Weapon 4", GC_WEPSLOT4, '4' },
	{ "Weapon 5", GC_WEPSLOT5, '5' },
	{ "Weapon 6", GC_WEPSLOT6, '6' },
	{ "Weapon 7", GC_WEPSLOT7, '7' },
	*/
	{ "Custom 1", GC_CUSTOM1, 'z' },
	{ "Custom 2", GC_CUSTOM2, 'x' },
	{ "Custom 3", GC_CUSTOM3, 'c' },
	{ "Pause", GC_PAUSE, 'p' },
	/* the menus' own keys, a prompt's too (M_Responder: Enter or Space is yes,
	 * Escape no) */
	{ "Enter", GC_NULL, KEY_ENTER },
	{ "Escape", GC_NULL, KEY_ESCAPE },
};
#define NBUTTONS ((int)(sizeof g_buttons / sizeof g_buttons[0]))

static const struct srb2_axis g_axes[] = {
	{ "Forward Move", -MAXPLMOVE, MAXPLMOVE },
	{ "Side Move", -MAXPLMOVE, MAXPLMOVE },
	{ "Turn", -32768, 32767 },
	{ "Aim", -32768, 32767 },
};
#define NAXES ((int)(sizeof g_axes / sizeof g_axes[0]))

/* the controller's state: what the frontend set for the next step, and what
 * the engine was last told (machine memory: a state restores both) */
static uint8_t g_held[NBUTTONS], g_down[NBUTTONS];
static int32_t g_axis[NAXES];

int srb2_input_button_count(void) { return NBUTTONS; }
const struct srb2_button *srb2_input_button(int i) { return i >= 0 && i < NBUTTONS ? &g_buttons[i] : NULL; }
int srb2_input_axis_count(void) { return NAXES; }
const struct srb2_axis *srb2_input_axis(int i) { return i >= 0 && i < NAXES ? &g_axes[i] : NULL; }

void srb2_input_set_button(int i, int held)
{
	if (i >= 0 && i < NBUTTONS)
		g_held[i] = held != 0;
}

void srb2_input_set_axis(int i, int32_t value)
{
	if (i < 0 || i >= NAXES)
		return;
	if (value < g_axes[i].min)
		value = g_axes[i].min;
	if (value > g_axes[i].max)
		value = g_axes[i].max;
	g_axis[i] = value;
}

/* the default keyboard scheme, whatever the configuration says */
void srb2_input_bind(void)
{
	G_CopyControls(gamecontrol, gamecontroldefault[gcs_fps], NULL, 0);
	G_CopyControls(gamecontrolbis, gamecontrolbisdefault[gcs_fps], NULL, 0);
	for (int i = 0; i < NBUTTONS; i++)
		if (g_buttons[i].control != GC_NULL)
		{
			gamecontrol[g_buttons[i].control][0] = g_buttons[i].key;
			gamecontrol[g_buttons[i].control][1] = KEY_NULL;
		}
}

/* a step's buttons as key events: releases first, then presses, each in the
 * controller's order */
void srb2_input_post(void)
{
	event_t ev;
	memset(&ev, 0, sizeof ev);
	for (int pass = 0; pass < 2; pass++)
		for (int i = 0; i < NBUTTONS; i++)
		{
			const int release = pass == 0;
			if (release ? (g_down[i] && !g_held[i]) : (!g_down[i] && g_held[i]))
			{
				ev.type = release ? ev_keyup : ev_keydown;
				ev.key = g_buttons[i].key;
				D_PostEvent(&ev);
				g_down[i] = g_held[i];
			}
		}
}

static int held(int control)
{
	for (int i = 0; i < NBUTTONS; i++)
		if (g_buttons[i].control == control)
			return g_held[i];
	return 0;
}

/* the axes, as the command G_BuildTiccmd starts from */
void srb2_input_base(ticcmd_t *cmd)
{
	memset(cmd, 0, sizeof *cmd);
	if (!held(GC_FORWARD) && !held(GC_BACKWARD))
		cmd->forwardmove = (SINT8)g_axis[0];
	if (!held(GC_STRAFELEFT) && !held(GC_STRAFERIGHT))
		cmd->sidemove = (SINT8)g_axis[1];
	/* the command's angle is counter-clockwise, its pitch up: negated, with
	 * -32768 kept in range */
	cmd->angleturn = (INT16)(g_axis[2] == -32768 ? 32767 : -g_axis[2]);
	cmd->aiming = (INT16)(g_axis[3] == -32768 ? 32767 : -g_axis[3]);
}
