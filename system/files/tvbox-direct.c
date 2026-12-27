// Loaded into cage (LD_PRELOAD): lets the app's picture go straight to the screen.
// cage 0.2 never tells the app which kind of buffer the screen itself can show, so the app picks
// one only the graphics chip can read and cage has to copy every single frame (5 of the 16.7 ms
// there are). wlroots knows the answer; it only has to be given the scene to say it for.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

struct wl_display;
struct wlr_renderer;
struct wlr_scene;
struct wlr_linux_dmabuf_v1;
bool wlr_renderer_init_wl_shm(struct wlr_renderer *, struct wl_display *);
struct wlr_linux_dmabuf_v1 *wlr_linux_dmabuf_v1_create_with_renderer(struct wl_display *, uint32_t, struct wlr_renderer *);
void wlr_scene_set_linux_dmabuf_v1(struct wlr_scene *, struct wlr_linux_dmabuf_v1 *);

static struct wl_display *display;
static struct wlr_renderer *renderer;

// only for cage, not for what it starts
__attribute__((constructor)) static void once(void) { unsetenv("LD_PRELOAD"); }

bool wlr_renderer_init_wl_display(struct wlr_renderer *r, struct wl_display *d)
{
    renderer = r;
    display = d;
    return wlr_renderer_init_wl_shm(r, d);
}

struct wlr_scene *wlr_scene_create(void)
{
    struct wlr_scene *(*real)(void) = (struct wlr_scene *(*)(void))dlsym(RTLD_NEXT, "wlr_scene_create");
    struct wlr_scene *scene = real();
    struct wlr_linux_dmabuf_v1 *buffers = scene ? wlr_linux_dmabuf_v1_create_with_renderer(display, 4, renderer) : NULL;
    if (buffers)
        wlr_scene_set_linux_dmabuf_v1(scene, buffers);
    return scene;
}
