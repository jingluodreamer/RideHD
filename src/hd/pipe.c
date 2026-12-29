#include "bridge.h"
#ifdef __APPLE__
#include "mac_film.h"
#endif

#include <SDL3/SDL.h>
#include <errno.h>
#include <fcntl.h>
#include <stdlib.h>
#ifdef _WIN32
#include <io.h>
#include <process.h>
#include <windows.h>
#else
#include <unistd.h>
#endif

static int output = -1;
static bool (*on_race)(void);
static void (*on_menu)(RRHDMenu *, RRHDPanel *);
static void (*on_view)(unsigned);
static uint32_t view_serial;
#ifdef __APPLE__
static bool original_video, film_started;

static void update_video(unsigned flags)
{
    original_video = (flags & 16) != 0;
    if (!original_video && !film_started) {
        film_started = true;
        rr_film_prepare();
    }
}
#endif

void rr_hd_open(bool (*race)(void), void (*menu)(RRHDMenu *, RRHDPanel *), void (*view)(unsigned))
{
    /* Reserve the original stdout for packets, including when a third-party
     * component logs to stdout. Only the window lives in the Godot process. */
#ifdef _WIN32
    /* Keep CR/LF and Ctrl+Z intact in both binary streams. */
    output = _dup(1);
    if (output < 0 || _dup2(2, 1) < 0 || _setmode(output, _O_BINARY) < 0 ||
        _setmode(0, _O_BINARY) < 0 || _putenv_s("RR95_HD_ZH", "1") != 0) exit(1);
    SDL_SetHintWithPriority(SDL_HINT_VIDEO_DRIVER, "dummy", SDL_HINT_OVERRIDE);
    SDL_SetHintWithPriority(SDL_HINT_RENDER_DRIVER, "software", SDL_HINT_OVERRIDE);
#else
    output = dup(STDOUT_FILENO);
    if (output < 0 || dup2(STDERR_FILENO, STDOUT_FILENO) < 0 ||
        fcntl(STDIN_FILENO, F_SETFL, O_NONBLOCK) < 0) exit(1);
    setenv("RR95_HD_ZH", "1", 1);
    setenv("SDL_VIDEO_DRIVER", "dummy", 1);
    setenv("SDL_RENDER_DRIVER", "software", 1);
#endif
    on_race = race;
    on_menu = menu;
    on_view = view;
}

static void send_all(const void *data, size_t size)
{
    const uint8_t *p = data;
    while (size) {
#ifdef _WIN32
        int n = _write(output, p, (unsigned)size);
#else
        ssize_t n = write(output, p, size);
        if (n < 0 && errno == EINTR) continue;
#endif
        if (n <= 0) _exit(0);
        size -= (size_t)n;
        p += n;
    }
}

void rr_hd_send(const void *data, uint32_t bytes)
{
    send_all(&bytes, sizeof bytes);
    send_all(data, bytes);
}

bool rr_hd_race(void)
{
    return on_race && on_race();
}

void rr_hd_movie(const uint32_t *xrgb, uint32_t width, uint32_t height, bool first)
{
    if (output < 0) return;
#ifdef __APPLE__
    if (!original_video && width == 320 && (height == 192 || height == 172) &&
        rr_film_frame(xrgb, height, first, send_all)) return;
#else
    (void)first;
#endif
    /* Source pixels are 0x00RRGGBB. Keep the original sample positions for
     * reconstruction in the canvas shader instead of scaling them twice. */
    uint32_t header[4] = {12 + width * height * 4, 4, width, height};
    send_all(header, sizeof header);
    send_all(xrgb, width * height * 4);
}

void rr_hd_picture(void *renderer, bool overlay)
{
    if (!on_menu) return;
    struct {
        uint32_t type, width, height;
        RRHDMenu menu;
    } header = {1, 0, 0, {0}};
    RRHDPanel panel = {0};
    on_menu(&header.menu, &panel);
    header.menu.view_serial = view_serial;
#ifdef __APPLE__
    if (view_serial) update_video(header.menu.view_flags);
#endif
    if (header.menu.screen == -2) return;
    if (overlay) header.menu.popup = 1;
    if (panel.count > 0 && !header.menu.popup) {
        /* Native menu actions become vector text and 3D models. Skip
         * reading/copying the unused software-rendered background. */
        header.type = 3;
        uint32_t length = sizeof header + sizeof panel;
        send_all(&length, sizeof length);
        send_all(&header, sizeof header);
        send_all(&panel, sizeof panel);
        return;
    }
    SDL_Surface *surface = SDL_RenderReadPixels(renderer, NULL);
    if (!surface) return;
    SDL_Surface *image = SDL_ConvertSurface(surface, SDL_PIXELFORMAT_RGBA32);
    SDL_DestroySurface(surface);
    if (!image) return;
    header.width = (uint32_t)image->w;
    header.height = (uint32_t)image->h;
    uint32_t bytes = sizeof header + header.width * header.height * 4;
    send_all(&bytes, sizeof bytes);
    send_all(&header, sizeof header);
    if (image->pitch == image->w * 4) {
        send_all(image->pixels, bytes - sizeof header);
    } else {
        for (int y = 0; y < image->h; ++y)
            send_all((uint8_t *)image->pixels + y * image->pitch, header.width * 4);
    }
    SDL_DestroySurface(image);
}

/* The parent writes fixed-size, atomic commands. SDL's synthetic events
 * take the same route as the port's automated keyboard and gamepad tests. */
void rr_hd_input(void *window)
{
    if (output < 0 || !window) return;
    static uint16_t cmd[4];
    static size_t pending;
    SDL_WindowID id = SDL_GetWindowID(window);
    for (;;) {
#ifdef _WIN32
        /* Anonymous Windows pipes block on an empty read. Poll before
         * reading so a frame can advance without a new key event. */
        DWORD available = 0;
        if (!PeekNamedPipe((HANDLE)_get_osfhandle(0), NULL, 0, NULL, &available, NULL)) _exit(0);
        if (!available) return;
        int n = _read(0, (uint8_t *)cmd + pending, (unsigned)(sizeof cmd - pending));
#else
        ssize_t n = read(STDIN_FILENO, (uint8_t *)cmd + pending, sizeof cmd - pending);
        if (n < 0 && errno == EINTR) continue;
        if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) return;
#endif
        if (n <= 0) _exit(0);
        pending += (size_t)n;
        if (pending < sizeof cmd) continue;
        pending = 0;
        SDL_Event event = {0};
        event.common.timestamp = SDL_GetTicksNS();
        switch (cmd[0]) {
        case 0:
            event.type = SDL_EVENT_QUIT;
            break;
        case 1:
            if (!cmd[1] || cmd[1] >= 256) continue;
            event.type = cmd[2] ? SDL_EVENT_KEY_DOWN : SDL_EVENT_KEY_UP;
            event.key.windowID = id;
            event.key.scancode = (SDL_Scancode)cmd[1];
            event.key.key = SDL_GetKeyFromScancode(event.key.scancode, SDL_KMOD_NONE, false);
            event.key.down = cmd[2] != 0;
            event.key.repeat = cmd[3] != 0;
            break;
        case 2:
            event.type = SDL_EVENT_MOUSE_MOTION;
            event.motion.windowID = id;
            event.motion.x = cmd[1];
            event.motion.y = cmd[2];
            break;
        case 3:
            event.type = cmd[3] ? SDL_EVENT_MOUSE_BUTTON_DOWN : SDL_EVENT_MOUSE_BUTTON_UP;
            event.button.windowID = id;
            event.button.button = SDL_BUTTON_LEFT;
            event.button.down = cmd[3] != 0;
            event.button.x = cmd[1];
            event.button.y = cmd[2];
            break;
        case 4:
            event.type = cmd[1] ? SDL_EVENT_WINDOW_FOCUS_GAINED : SDL_EVENT_WINDOW_FOCUS_LOST;
            event.window.windowID = id;
            break;
        case 5:
            view_serial = cmd[2];
            on_view(cmd[1]);
#ifdef __APPLE__
            update_video(cmd[1]);
#endif
            continue;
        default:
            continue;
        }
        if (cmd[0] == 2 || cmd[0] == 3) {
            int width, height;
            if (SDL_GetWindowSize(window, &width, &height)) {
                float x = cmd[1] * (width / 640.0f);
                float y = cmd[2] * (height / 480.0f);
                if (cmd[0] == 2) { event.motion.x = x; event.motion.y = y; }
                else { event.button.x = x; event.button.y = y; }
            }
        }
        SDL_PushEvent(&event);
    }
}
