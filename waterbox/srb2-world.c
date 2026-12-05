/* srb2-world.c - the level as scripts read it: two read-only memory areas,
 * copied from the game after every step.
 *
 * "Objects": every object in the level (players, enemies, items, scenery,
 * missiles), one record in each of OBJECT_SLOTS slots. An object keeps its
 * slot for as long as it lives, and has an ID no other object of the run
 * had, so a script can follow it from frame to frame. A slot with ID 0 is
 * empty.
 *
 * "Level": the layout of the map as it is now - sectors (floor and ceiling,
 * with their slopes), lines (with the sectors on both sides) and 3D floors.
 * Moving floors and polyobjects change it as they move.
 *
 * Both are in the machine's memory, so a savestate carries them. A record is
 * written only when it differs from what is there: memory that is not
 * written costs a savestate nothing. Nothing here changes the game; the one
 * thing written into it is an object's ID (patches/0012), which the game
 * never reads. */
#include <stddef.h>
#include <stdio.h>
#include <string.h>

#include "doomdef.h"
#include "doomstat.h"
#include "info.h"
#include "p_local.h"
#include "p_slopes.h"
#include "p_tick.h"
#include "r_state.h"
#include "taglist.h"

#include "srb2-world.h"

#define OBJECT_SLOTS 8192
#define SECTOR_SLOTS 16384
#define LINE_SLOTS 65536
#define FLOOR3D_SLOTS 16384

/* every field is 4 bytes, so the records have no padding */
struct object_rec
{
	UINT32 id;                /* 0: an empty slot */
	UINT32 type;              /* the object's type, SRB2's mobjtype_t */
	INT32 thing_number;       /* the type's number in a map editor, -1 if none */
	INT32 x, y, z;            /* 16.16 */
	INT32 momx, momy, momz;   /* 16.16 */
	UINT32 angle;             /* 2^32 a turn */
	INT32 radius, height;     /* 16.16 */
	INT32 floorz, ceilingz;   /* 16.16 */
	INT32 health;
	UINT32 flags, flags2, eflags;
	UINT32 state;             /* SRB2's statenum_t */
};

struct objects_block
{
	UINT32 count;             /* slots in use */
	UINT32 total;             /* objects in the level: more than count if the slots ran out */
	UINT32 end;               /* one past the highest slot in use */
	UINT32 last_id;           /* the last ID given */
	struct object_rec slot[OBJECT_SLOTS];
};

struct plane_rec
{
	INT32 sloped;             /* 0 or 1; the rest is 0 for a flat plane */
	INT32 ox, oy, oz;         /* the slope's origin, 16.16 */
	INT32 dx, dy;             /* the way it rises, 16.16 */
	INT32 rise;               /* units up per unit along (dx, dy), 16.16 */
};

struct sector_rec
{
	INT32 floorz, ceilingz;   /* 16.16; of a sloped plane, the height without the slope */
	INT32 tag;
	UINT32 special_flags;     /* sector->specialflags */
	INT32 damage_type;        /* sector->damagetype */
	INT32 light;
	struct plane_rec floor, ceiling;
};

struct line_rec
{
	INT32 x1, y1, x2, y2;     /* 16.16 */
	INT32 front, back;        /* sector numbers, -1 for none */
	INT32 flags, special, tag;
};

struct floor3d_rec
{
	INT32 sector;             /* the sector it stands in */
	INT32 control;            /* the sector that gives it its heights and slopes */
	INT32 topz, bottomz;      /* 16.16 */
	UINT32 flags;             /* SRB2's ffloortype_e: solid, water and so on */
	INT32 line;               /* the line that made it */
};

struct level_block
{
	INT32 map;                /* 0 when no level is running */
	UINT32 sector_count, line_count, floor3d_count; /* as the level has them */
	struct sector_rec sector[SECTOR_SLOTS];
	struct line_rec line[LINE_SLOTS];
	struct floor3d_rec floor3d[FLOOR3D_SLOTS];
};

static struct objects_block g_objects;
static struct level_block g_level;

static void put(void *at, const void *rec, size_t size)
{
	if (memcmp(at, rec, size))
		memcpy(at, rec, size);
}

#define PUT(field, value) do { __typeof__(field) put_v = (value); put(&(field), &put_v, sizeof put_v); } while (0)

static boolean live(const thinker_t *th)
{
	return th->function != (actionf_p1)P_RemoveThinkerDelayed;
}

/* the object's slot, if it already has one */
static int slot_of(const mobj_t *mo)
{
	const UINT32 s = mo->chimera_slot;
	if (!mo->chimera_id || s >= OBJECT_SLOTS || g_objects.slot[s].id != mo->chimera_id)
		return -1;
	return (int)s;
}

static void update_objects(boolean in_level)
{
	UINT8 used[OBJECT_SLOTS];
	UINT32 count = 0, total = 0, end = 0, free_slot = 0;
	thinker_t *const head = &thlist[THINK_MOBJ];
	memset(used, 0, sizeof used);

	if (in_level)
		for (thinker_t *th = head->next; th && th != head; th = th->next)
		{
			const int s = live(th) ? slot_of((const mobj_t *)th) : -1;
			if (s >= 0)
				used[s] = 1;
		}

	/* empty the slots of the objects that are gone */
	const struct object_rec none = {0};
	for (UINT32 s = 0; s < g_objects.end; s++)
		if (!used[s])
			put(&g_objects.slot[s], &none, sizeof none);

	if (in_level)
		for (thinker_t *th = head->next; th && th != head; th = th->next)
		{
			if (!live(th))
				continue;
			mobj_t *mo = (mobj_t *)th;
			total++;
			int s = slot_of(mo);
			if (s < 0)
			{
				while (free_slot < OBJECT_SLOTS && used[free_slot])
					free_slot++;
				if (free_slot == OBJECT_SLOTS)
					continue;
				s = (int)free_slot;
				used[s] = 1;
				mo->chimera_id = ++g_objects.last_id;
				mo->chimera_slot = (UINT32)s;
			}
			struct object_rec r;
			r.id = mo->chimera_id;
			r.type = (UINT32)mo->type;
			r.thing_number = mo->info->doomednum;
			r.x = mo->x;
			r.y = mo->y;
			r.z = mo->z;
			r.momx = mo->momx;
			r.momy = mo->momy;
			r.momz = mo->momz;
			r.angle = mo->angle;
			r.radius = mo->radius;
			r.height = mo->height;
			r.floorz = mo->floorz;
			r.ceilingz = mo->ceilingz;
			r.health = mo->health;
			r.flags = (UINT32)mo->flags;
			r.flags2 = (UINT32)mo->flags2;
			r.eflags = (UINT32)mo->eflags;
			r.state = (UINT32)(mo->state - states);
			put(&g_objects.slot[s], &r, sizeof r);
			count++;
			if ((UINT32)s >= end)
				end = (UINT32)s + 1;
		}

	PUT(g_objects.count, count);
	PUT(g_objects.total, total);
	PUT(g_objects.end, end);
}

static struct plane_rec plane(const pslope_t *slope)
{
	struct plane_rec p = {0};
	if (slope)
	{
		p.sloped = 1;
		p.ox = slope->o.x;
		p.oy = slope->o.y;
		p.oz = slope->o.z;
		p.dx = slope->d.x;
		p.dy = slope->d.y;
		p.rise = slope->zdelta;
	}
	return p;
}

static void update_level(boolean in_level)
{
	UINT32 floors = 0;
	if (!in_level)
	{
		/* the records stay as they were: the counts say there are none */
		PUT(g_level.map, 0);
		PUT(g_level.sector_count, 0);
		PUT(g_level.line_count, 0);
		PUT(g_level.floor3d_count, 0);
		return;
	}
	for (size_t i = 0; i < numsectors; i++)
	{
		const sector_t *sec = &sectors[i];
		if (i < SECTOR_SLOTS)
		{
			struct sector_rec r;
			r.floorz = sec->floorheight;
			r.ceilingz = sec->ceilingheight;
			r.tag = Tag_FGet(&sec->tags);
			r.special_flags = (UINT32)sec->specialflags;
			r.damage_type = (INT32)sec->damagetype;
			r.light = sec->lightlevel;
			r.floor = plane(sec->f_slope);
			r.ceiling = plane(sec->c_slope);
			put(&g_level.sector[i], &r, sizeof r);
		}
		for (const ffloor_t *f = sec->ffloors; f; f = f->next, floors++)
		{
			if (floors >= FLOOR3D_SLOTS)
				continue;
			struct floor3d_rec r;
			r.sector = (INT32)i;
			r.control = (INT32)f->secnum;
			r.topz = *f->topheight;
			r.bottomz = *f->bottomheight;
			r.flags = (UINT32)f->fofflags;
			r.line = f->master ? (INT32)(f->master - lines) : -1;
			put(&g_level.floor3d[floors], &r, sizeof r);
		}
	}
	for (size_t i = 0; i < numlines && i < LINE_SLOTS; i++)
	{
		const line_t *l = &lines[i];
		struct line_rec r;
		r.x1 = l->v1->x;
		r.y1 = l->v1->y;
		r.x2 = l->v2->x;
		r.y2 = l->v2->y;
		r.front = l->frontsector ? (INT32)(l->frontsector - sectors) : -1;
		r.back = l->backsector ? (INT32)(l->backsector - sectors) : -1;
		r.flags = l->flags;
		r.special = l->special;
		r.tag = Tag_FGet(&l->tags);
		put(&g_level.line[i], &r, sizeof r);
	}
	PUT(g_level.map, (INT32)gamemap);
	PUT(g_level.sector_count, (UINT32)numsectors);
	PUT(g_level.line_count, (UINT32)numlines);
	PUT(g_level.floor3d_count, floors);
}

void srb2_world_update(void)
{
	const boolean in_level = gamestate == GS_LEVEL;
	update_objects(in_level);
	update_level(in_level);
}

const char *srb2_world_domain_name(int i)
{
	return i == 0 ? "Objects" : i == 1 ? "Level" : "";
}

unsigned char *srb2_world_domain_ptr(int i)
{
	return i == 0 ? (unsigned char *)&g_objects : i == 1 ? (unsigned char *)&g_level : NULL;
}

long long srb2_world_domain_size(int i)
{
	return i == 0 ? (long long)sizeof g_objects : i == 1 ? (long long)sizeof g_level : 0;
}

void srb2_world_properties(char *json, size_t size, int *n)
{
#define P(...) *n += snprintf(json + *n, size - (size_t)*n, __VA_ARGS__)
#define ONE(name, domain, offset, type, group, desc) \
	P(",\n    { \"name\": \"%s\", \"domain\": \"%s\", \"offset\": %d, \"type\": \"%s\", \"group\": \"%s\", " \
	  "\"writable\": false, \"description\": \"%s\" }", name, domain, (int)(offset), type, group, desc)
#define MANY(name, domain, offset, type, count, stride, group, desc) \
	P(",\n    { \"name\": \"%s\", \"domain\": \"%s\", \"offset\": %d, \"type\": \"%s\", \"count\": %d, " \
	  "\"stride\": %d, \"group\": \"%s\", \"writable\": false, \"description\": \"%s\" }", \
	  name, domain, (int)(offset), type, count, (int)(stride), group, desc)
#define OBJ(name, field, type, desc) \
	MANY("Object." name, "Objects", offsetof(struct objects_block, slot) + offsetof(struct object_rec, field), \
	     type, OBJECT_SLOTS, sizeof(struct object_rec), "Object", desc)
#define SEC(name, field, type, desc) \
	MANY("Sector." name, "Level", offsetof(struct level_block, sector) + offsetof(struct sector_rec, field), \
	     type, SECTOR_SLOTS, sizeof(struct sector_rec), "Sector", desc)
#define LIN(name, field, type, desc) \
	MANY("Line." name, "Level", offsetof(struct level_block, line) + offsetof(struct line_rec, field), \
	     type, LINE_SLOTS, sizeof(struct line_rec), "Line", desc)
#define FL3(name, field, desc, type) \
	MANY("3D Floor." name, "Level", offsetof(struct level_block, floor3d) + offsetof(struct floor3d_rec, field), \
	     type, FLOOR3D_SLOTS, sizeof(struct floor3d_rec), "3D Floor", desc)
	ONE("Objects.Count", "Objects", offsetof(struct objects_block, count), "u32", "Objects", "property.objects_count");
	ONE("Objects.Total", "Objects", offsetof(struct objects_block, total), "u32", "Objects", "property.objects_total");
	ONE("Objects.End", "Objects", offsetof(struct objects_block, end), "u32", "Objects", "property.objects_end");
	OBJ("ID", id, "u32", "property.object_id");
	OBJ("Type", type, "u32", "property.object_type");
	OBJ("Thing Number", thing_number, "s32", "property.object_thing_number");
	OBJ("X", x, "s32", "property.object_position");
	OBJ("Y", y, "s32", "property.object_position");
	OBJ("Z", z, "s32", "property.object_position");
	OBJ("Momentum X", momx, "s32", "property.object_momentum");
	OBJ("Momentum Y", momy, "s32", "property.object_momentum");
	OBJ("Momentum Z", momz, "s32", "property.object_momentum");
	OBJ("Angle", angle, "u32", "property.object_angle");
	OBJ("Radius", radius, "s32", "property.object_size");
	OBJ("Height", height, "s32", "property.object_size");
	OBJ("Floor Z", floorz, "s32", "property.object_floor_ceiling");
	OBJ("Ceiling Z", ceilingz, "s32", "property.object_floor_ceiling");
	OBJ("Health", health, "s32", "property.object_health");
	OBJ("Flags", flags, "u32", "property.object_flags");
	OBJ("Flags 2", flags2, "u32", "property.object_flags");
	OBJ("Extra Flags", eflags, "u32", "property.object_flags");
	OBJ("State", state, "u32", "property.object_state");
	ONE("Level.Map", "Level", offsetof(struct level_block, map), "s32", "Level", "property.level_map");
	ONE("Level.Sectors", "Level", offsetof(struct level_block, sector_count), "u32", "Level", "property.level_counts");
	ONE("Level.Lines", "Level", offsetof(struct level_block, line_count), "u32", "Level", "property.level_counts");
	ONE("Level.3D Floors", "Level", offsetof(struct level_block, floor3d_count), "u32", "Level", "property.level_counts");
	SEC("Floor Z", floorz, "s32", "property.sector_heights");
	SEC("Ceiling Z", ceilingz, "s32", "property.sector_heights");
	SEC("Tag", tag, "s32", "property.sector_tag");
	SEC("Special Flags", special_flags, "u32", "property.sector_special");
	SEC("Damage Type", damage_type, "s32", "property.sector_special");
	SEC("Light", light, "s32", "property.sector_light");
	SEC("Floor Sloped", floor.sloped, "s32", "property.sector_slope");
	SEC("Floor Slope X", floor.ox, "s32", "property.sector_slope");
	SEC("Floor Slope Y", floor.oy, "s32", "property.sector_slope");
	SEC("Floor Slope Z", floor.oz, "s32", "property.sector_slope");
	SEC("Floor Slope DX", floor.dx, "s32", "property.sector_slope");
	SEC("Floor Slope DY", floor.dy, "s32", "property.sector_slope");
	SEC("Floor Slope Rise", floor.rise, "s32", "property.sector_slope");
	SEC("Ceiling Sloped", ceiling.sloped, "s32", "property.sector_slope");
	SEC("Ceiling Slope X", ceiling.ox, "s32", "property.sector_slope");
	SEC("Ceiling Slope Y", ceiling.oy, "s32", "property.sector_slope");
	SEC("Ceiling Slope Z", ceiling.oz, "s32", "property.sector_slope");
	SEC("Ceiling Slope DX", ceiling.dx, "s32", "property.sector_slope");
	SEC("Ceiling Slope DY", ceiling.dy, "s32", "property.sector_slope");
	SEC("Ceiling Slope Rise", ceiling.rise, "s32", "property.sector_slope");
	LIN("X1", x1, "s32", "property.line_ends");
	LIN("Y1", y1, "s32", "property.line_ends");
	LIN("X2", x2, "s32", "property.line_ends");
	LIN("Y2", y2, "s32", "property.line_ends");
	LIN("Front Sector", front, "s32", "property.line_sectors");
	LIN("Back Sector", back, "s32", "property.line_sectors");
	LIN("Flags", flags, "s32", "property.line_flags");
	LIN("Special", special, "s32", "property.line_special");
	LIN("Tag", tag, "s32", "property.line_tag");
	FL3("Sector", sector, "property.floor3d_sector", "s32");
	FL3("Control Sector", control, "property.floor3d_control", "s32");
	FL3("Top Z", topz, "property.floor3d_heights", "s32");
	FL3("Bottom Z", bottomz, "property.floor3d_heights", "s32");
	FL3("Flags", flags, "property.floor3d_flags", "u32");
	FL3("Line", line, "property.floor3d_line", "s32");
#undef FL3
#undef LIN
#undef SEC
#undef OBJ
#undef MANY
#undef ONE
#undef P
}
