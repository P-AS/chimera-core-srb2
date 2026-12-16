/* gl_bridge.c - the guest's end of Chimera's GPU bridge, and the surface
 * SRB2's OpenGL renderer draws into.
 *
 * The package asks for OpenGL's compatibility profile (waterbox.config's
 * video.glProfile), so the renderer's OpenGL 1.x calls go to the driver as
 * they are: GetGLFunc answers a name with the bridge's wrapper for it
 * (gl-bridge-list.txt). What is left to do here is what upstream's window did.
 * A context made with no window has no default framebuffer, so the renderer
 * draws into one made here, read back once a frame.
 *
 * In its own file because it is built against glad's GL declarations, which
 * cannot share a file with the renderer's headers (compat/GL/).
 *
 * Guest only: the native reference has no bridge. */
#ifdef CHIMERA_GUEST

#include <glad/gl.h>

#include <stdint.h>
#include <stdio.h>

#include "gl-bridge.h"

#include "chimera-platform.h"

static GLuint g_fbo, g_color, g_depth;

static void make_framebuffer(int w, int h)
{
	glGenFramebuffers(1, &g_fbo);
	glGenRenderbuffers(1, &g_color);
	glGenRenderbuffers(1, &g_depth);
	glBindRenderbuffer(GL_RENDERBUFFER, g_color);
	glRenderbufferStorage(GL_RENDERBUFFER, GL_RGBA8, w, h);
	glBindRenderbuffer(GL_RENDERBUFFER, g_depth);
	glRenderbufferStorage(GL_RENDERBUFFER, GL_DEPTH24_STENCIL8, w, h);
	glBindFramebuffer(GL_FRAMEBUFFER, g_fbo);
	glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_RENDERBUFFER, g_color);
	glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_STENCIL_ATTACHMENT, GL_RENDERBUFFER, g_depth);
	if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE)
		fprintf(stderr, "chimera gl: the %dx%d framebuffer is not complete\n", w, h);
}

int glb_start(void *bridge, int w, int h)
{
	if (!chimera_gl_install((chimera_gl_bridge_fn)bridge))
		return 0;
	/* a Chimera that does not know video.glProfile makes a core-profile
	 * context, where the renderer's calls all fail. OpenGL older than 3.2 has
	 * no profiles, and leaves the mask 0 */
	GLint profile = 0;
	glGetIntegerv(GL_CONTEXT_PROFILE_MASK, &profile);
	while (glGetError() != GL_NO_ERROR)
		;
	if (profile & GL_CONTEXT_CORE_PROFILE_BIT)
	{
		fprintf(stderr, "chimera gl: the context is OpenGL's core profile; this Chimera is too old\n");
		return 0;
	}
	make_framebuffer(w, h);
	return 1;
}

/* a new size: the framebuffer again */
void glb_surface(int w, int h)
{
	glDeleteFramebuffers(1, &g_fbo);
	glDeleteRenderbuffers(1, &g_color);
	glDeleteRenderbuffers(1, &g_depth);
	make_framebuffer(w, h);
}

uint64_t glb_context_id(void) { return chimera_gl_context_id(); }

/* in a context that replaced the one this file's objects were made in: the
 * framebuffer again, and the two client arrays the renderer turns on when it
 * clears the screen and then counts on in what it draws without clearing.
 * The old names are deleted first (glb_surface): in the new context they are
 * empty objects Chimera made to keep the numbers taken. Nothing but this file
 * makes framebuffers and renderbuffers, so they cannot be another object's */
void glb_restore(int w, int h)
{
	glb_surface(w, h);
	glEnableClientState(GL_VERTEX_ARRAY);
	glEnableClientState(GL_TEXTURE_COORD_ARRAY);
}

/* the frame, BGRA, top row first, from the framebuffer */
void glb_read_frame(uint32_t *out, uint32_t *scratch, int w, int h)
{
	glPixelStorei(GL_PACK_ALIGNMENT, 4);
	glReadPixels(0, 0, w, h, GL_BGRA, GL_UNSIGNED_BYTE, scratch);
	for (int y = 0; y < h; y++)
	{
		const uint32_t *src = scratch + (size_t)(h - 1 - y) * w;
		uint32_t *dst = out + (size_t)y * w;
		for (int x = 0; x < w; x++)
			dst[x] = src[x] | 0xFF000000u;
	}
}

void *glb_proc(const char *name) { return chimera_gl_lookup(name); }

#endif /* CHIMERA_GUEST */
