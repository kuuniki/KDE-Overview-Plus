// Sends fake keyboard and mouse input to a test KWin, and prints when each event was sent.
// Usage: fakeinput key 125 sleep 300 move 100 200 click 272 type hello down 1 up 1
// Each line is "release <ms since 1970> <ns on the monotonic clock>". With FAKEINPUT_PRESSES set, presses print too.
// Only works when KWin runs with KWIN_WAYLAND_NO_PERMISSION_CHECKS=1.
#include "fake-input-client.h"
#include <linux/input-event-codes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>

static struct org_kde_kwin_fake_input *fake;
static struct wl_display *display;

static void global(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version)
{
    if (!strcmp(interface, org_kde_kwin_fake_input_interface.name)) {
        fake = wl_registry_bind(registry, name, &org_kde_kwin_fake_input_interface, version < 5 ? version : 5);
    }
}

static void global_remove(void *data, struct wl_registry *registry, uint32_t name)
{
}

static const struct wl_registry_listener listener = {global, global_remove};

static void stamp(const char *what)
{
    struct timespec now, mono;
    clock_gettime(CLOCK_REALTIME, &now);
    clock_gettime(CLOCK_MONOTONIC, &mono);
    printf("%s %.3f %lld\n", what, now.tv_sec * 1000.0 + now.tv_nsec / 1e6, mono.tv_sec * 1000000000LL + mono.tv_nsec);
    fflush(stdout);
}

static void key(int code, int state)
{
    org_kde_kwin_fake_input_keyboard_key(fake, code, state);
    wl_display_flush(display);
    if (!state) {
        stamp("release");
    } else if (getenv("FAKEINPUT_PRESSES")) {
        stamp("press");
    }
}

int main(int argc, char **argv)
{
    static const char *rows = "qwertyuiop\0\0\0\0asdfghjkl\0\0\0\0\0zxcvbnm";
    display = wl_display_connect(NULL);
    if (!display) {
        fprintf(stderr, "no wayland display\n");
        return 1;
    }
    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &listener, NULL);
    wl_display_roundtrip(display);
    if (!fake) {
        fprintf(stderr, "no fake input\n");
        return 1;
    }
    org_kde_kwin_fake_input_authenticate(fake, "kde-overview tests", "automated tests");
    wl_display_roundtrip(display);

    for (int i = 1; i < argc; i++) {
        const char *cmd = argv[i];
        if (!strcmp(cmd, "key")) {
            const int code = atoi(argv[++i]);
            // A finger stays on a key for a moment. FAKEINPUT_HOLD sets how long, in ms.
            const char *hold = getenv("FAKEINPUT_HOLD");
            key(code, 1);
            usleep((hold ? atoi(hold) : 30) * 1000);
            key(code, 0);
        } else if (!strcmp(cmd, "down")) {
            key(atoi(argv[++i]), 1);
        } else if (!strcmp(cmd, "up")) {
            key(atoi(argv[++i]), 0);
        } else if (!strcmp(cmd, "sleep")) {
            usleep(atoi(argv[++i]) * 1000);
        } else if (!strcmp(cmd, "move")) {
            const int x = atoi(argv[++i]), y = atoi(argv[++i]);
            org_kde_kwin_fake_input_pointer_motion_absolute(fake, wl_fixed_from_int(x), wl_fixed_from_int(y));
        } else if (!strcmp(cmd, "press") || !strcmp(cmd, "drop") || !strcmp(cmd, "click")) {
            const int button = atoi(argv[++i]);
            if (strcmp(cmd, "drop")) {
                org_kde_kwin_fake_input_button(fake, button, 1);
            }
            if (!strcmp(cmd, "click")) {
                wl_display_flush(display);
                usleep(30000);
            }
            if (strcmp(cmd, "press")) {
                org_kde_kwin_fake_input_button(fake, button, 0);
            }
        } else if (!strcmp(cmd, "wheel")) {
            org_kde_kwin_fake_input_axis(fake, WL_POINTER_AXIS_VERTICAL_SCROLL, wl_fixed_from_int(atoi(argv[++i])));
        } else if (!strcmp(cmd, "type")) {
            for (const char *c = argv[++i]; *c; c++) {
                for (int k = 0; k < 35; k++) {
                    if (rows[k] == *c) {
                        key(KEY_Q + k, 1);
                        key(KEY_Q + k, 0);
                        usleep(20000);
                    }
                }
            }
        }
        wl_display_roundtrip(display);
    }
    return 0;
}
