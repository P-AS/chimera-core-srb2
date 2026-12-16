/* ogl_chimera.c - SRB2's OpenGL renderer without a window (upstream's
 * sdl/ogl_sdl.c, less SDL). The renderer (hardware/, r_opengl/) is upstream's,
 * unchanged: it reaches OpenGL only through GetGLFunc, by name, and this file
 * answers it.
 *
 * The answer is the machine's GPU, outside the sandbox, through the GPU bridge
 * Chimera offers, on a context of OpenGL's compatibility profile, so the
 * renderer's calls reach the driver as they are (gl_bridge.c). A finished
 * frame is read back from the framebuffer there (chimera_gl_frame) before the
 * renderer draws the screen texture back for the next frame's effects, as
 * upstream does after its swap.
 * The GL is not the machine's: a state brings back names whose objects are
 * gone, so at the top of every step a moved context (the bridge's id) or a
 * state loaded since makes the renderer delete every name and make its
 * objects again (chimera_gl_step, patches/0008).
 *
 * No bridge offered, or one that will not start, and LoadGL fails: the engine
 * draws in software, which is another game (i_video.c), so the log says why.
 * The native reference has no OpenGL at all. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* the renderer's Init, as SRB2's objects are built (sources.mk's
 * SRB2_RENAMES): the core's own Init is its export */
#define Init r_opengl_Init

#include "doomdef.h"
#include "doomstat.h"
#include "command.h"
#include "console.h"
#include "i_video.h"
#include "screen.h"
#include "v_video.h"
#include "hardware/r_opengl/r_opengl.h"
#include "hardware/hw_main.h"

#include <emulibc.h>

#include "chimera-platform.h"

/* what upstream's ogl_sdl.c defines for r_opengl */
PFNglClear pglClear;
PFNglGetIntegerv pglGetIntegerv;
PFNglGetString pglGetString;
INT32 oglflags = 0;

static UINT32 *g_frame;   /* the last finished frame */
static UINT32 *g_scratch; /* the bridge's readback, bottom row first */
static INT32 g_w, g_h;

/* the bridge: the host's callback (offered before Init), whether the renderer
 * draws through it, the context its objects were made in, and whether a state
 * was loaded since the last step. The last two are the host's, not the
 * machine's, and stay out of savestates (ECL_INVISIBLE): the id is another
 * one after every load, so two loads of one state would not save the same */
static uint64_t g_bridge_fn;
static int g_bridged;
static ECL_INVISIBLE uint64_t g_context;
static ECL_INVISIBLE int g_loaded;

void chimera_gl_bridge_offer(uint64_t fn)
{
	g_bridge_fn = fn;
}

void chimera_gl_state_loaded(void)
{
	g_loaded = 1;
}

void chimera_gl_step(void)
{
#ifdef CHIMERA_GUEST
	if (!g_bridged)
		return;
	const uint64_t live = glb_context_id();
	if (!g_loaded && (live == 0 || live == g_context))
		return;
	/* every name deleted (hw_main.c's HWR_ContextLost, and glb_restore for the
	 * framebuffer's), then the framebuffer and the renderer's objects made
	 * again. Chimera keeps the old names taken in the new context, so one that
	 * is only forgotten stays taken, and the numbers rise with every load */
	fprintf(stderr, "chimera: the GL context moved (%s); the renderer is made again\n",
		g_loaded ? "a state was loaded" : "a new context");
	HWR_ContextLost();
	glb_restore(g_w, g_h);
	HWR_ContextRestored();
	g_context = live;
	g_loaded = 0;
#endif
}

void *GetGLFunc(const char *proc)
{
#ifdef CHIMERA_GUEST
	return g_bridged ? glb_proc(proc) : NULL;
#else
	(void)proc;
	return NULL;
#endif
}

/* the bridge's context, then the renderer's functions; no bridge, no GL */
boolean LoadGL(void)
{
#ifdef CHIMERA_GUEST
	if (!g_bridged)
	{
		g_w = BASEVIDWIDTH;
		g_h = BASEVIDHEIGHT;
		if (!g_bridge_fn || !glb_start((void *)(uintptr_t)g_bridge_fn, g_w, g_h))
		{
			fprintf(stderr, "chimera: WARNING: no GPU bridge for the OpenGL renderer (%s)\n",
				g_bridge_fn ? "Chimera's would not start" : "Chimera offered none");
			return false;
		}
		g_bridged = 1;
		g_context = glb_context_id();
		fprintf(stderr, "chimera: OpenGL on the GPU outside the sandbox, through Chimera's bridge\n");
	}
	return SetupGLfunc();
#else
	fprintf(stderr, "chimera: WARNING: the native reference has no OpenGL\n");
	return false;
#endif
}

/* upstream's OglSdlSurface: the surface at the mode's size, then the
 * renderer's states and its start (HWR_Startup, once) */
boolean OglSdlSurface(INT32 w, INT32 h)
{
	static boolean first_init = false;
	int majorGL = 0, minorGL = 0;

#ifdef CHIMERA_GUEST
	if (!g_bridged)
		return false;
	if (w != g_w || h != g_h)
		glb_surface(w, h);
	g_w = w;
	g_h = h;
	free(g_scratch);
	g_scratch = calloc((size_t)w * h, 4);
	free(g_frame);
	g_frame = calloc((size_t)w * h, 4);
#endif

	oglflags = 0;
	if (!first_init)
	{
		gl_version = pglGetString(GL_VERSION);
		gl_renderer = pglGetString(GL_RENDERER);
		gl_extensions = pglGetString(GL_EXTENSIONS);
		CONS_Printf("OpenGL %s, %s\n", gl_version, gl_renderer);
	}
	first_init = true;

	if (isExtAvailable("GL_EXT_texture_filter_anisotropic", gl_extensions))
		pglGetIntegerv(GL_MAX_TEXTURE_MAX_ANISOTROPY_EXT, &maximumAnisotropy);
	else
		maximumAnisotropy = 1;

	if (sscanf((const char *)gl_version, "%d.%d", &majorGL, &minorGL) && (!(majorGL == 1 && minorGL <= 3)))
		supportMipMap = true;
	else
		supportMipMap = false;

	SetupGLFunc4();

	glanisotropicmode_cons_t[1].value = maximumAnisotropy;

	SetModelView(w, h);
	SetStates();
	pglClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);

	HWR_Startup();
	textureformatGL = GL_RGBA;
	return true;
}

/* upstream's OglSdlFinishUpdate: the final screen texture drawn into the
 * surface, which is then the frame; the swap is the copy */
void OglSdlFinishUpdate(boolean waitvbl)
{
	(void)waitvbl;
	HWR_MakeScreenFinalTexture();
	HWR_DrawScreenFinalTexture(vid.width, vid.height);
#ifdef CHIMERA_GUEST
	if (g_bridged && g_frame && g_scratch)
		glb_read_frame(g_frame, g_scratch, g_w, g_h);
#endif

	GClipRect(0, 0, vid.width, vid.height, NZCLIP_PLANE);

	// Sryder:	We need to draw the final screen texture again into the other buffer in the original position so that
	//			effects that want to take the old screen can do so after this
	// Generic2 has the screen image without palette rendering brightness adjustments.
	// Using that here will prevent brightness adjustments being applied twice.
	DrawScreenTexture(HWD_SCREENTEXTURE_GENERIC2, NULL, 0);
}

EXPORT void HWRAPI(OglSdlSetPalette) (RGBA_t *palette)
{
	size_t palsize = (sizeof(RGBA_t) * 256);
	// on a palette change, you have to reload all of the textures
	if (memcmp(&myPaletteData, palette, palsize))
	{
		memcpy(&myPaletteData, palette, palsize);
		Flush();
	}
}

/* upstream's sdl/hwsym_sdl.c: the renderer's entry points by name, for
 * i_video.c's VID_StartupOpenGL (only a file that includes r_opengl.h, with
 * _CREATE_DLL_, sees them as functions) */
#define GETFUNC(func) \
	else if (0 == strcmp(#func, funcName)) \
		funcPointer = &func \

void *hwSym(const char *funcName, void *handle)
{
	void *funcPointer = NULL;
	(void)handle;
	if (0 == strcmp("SetTexturePalette", funcName))
		funcPointer = &OglSdlSetPalette;

	GETFUNC(Init);
	GETFUNC(Draw2DLine);
	GETFUNC(DrawPolygon);
	GETFUNC(DrawIndexedTriangles);
	GETFUNC(RenderSkyDome);
	GETFUNC(SetBlend);
	GETFUNC(ClearBuffer);
	GETFUNC(SetTexture);
	GETFUNC(UpdateTexture);
	GETFUNC(DeleteTexture);
	GETFUNC(ReadScreenTexture);
	GETFUNC(GClipRect);
	GETFUNC(ClearMipMapCache);
	GETFUNC(SetSpecialState);
	GETFUNC(GetTextureUsed);
	GETFUNC(DrawModel);
	GETFUNC(CreateModelVBOs);
	GETFUNC(SetTransform);
	GETFUNC(PostImgRedraw);
	GETFUNC(FlushScreenTextures);
	GETFUNC(DoScreenWipe);
	GETFUNC(DrawScreenTexture);
	GETFUNC(MakeScreenTexture);
	GETFUNC(DrawScreenFinalTexture);

	GETFUNC(InitShaders);
	GETFUNC(LoadShader);
	GETFUNC(CompileShader);
	GETFUNC(SetShader);
	GETFUNC(UnSetShader);

	GETFUNC(SetShaderInfo);

	GETFUNC(SetPaletteLookup);
	GETFUNC(CreateLightTable);
	GETFUNC(UpdateLightTable);
	GETFUNC(ClearLightTables);
	GETFUNC(SetScreenPalette);
	GETFUNC(DeleteVBO);
	GETFUNC(ContextLost);
	GETFUNC(ContextRestored);

	if (!funcPointer)
		I_Error("hwSym: no renderer function %s", funcName);
	return funcPointer;
}

/* the last finished frame, BGRA, top row first; NULL before the first */
const UINT32 *chimera_gl_frame(void)
{
	return g_frame;
}
