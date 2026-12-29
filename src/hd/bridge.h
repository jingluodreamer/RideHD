#ifndef RR95_HD_BRIDGE_H
#define RR95_HD_BRIDGE_H

#include <stdbool.h>
#include <stdint.h>

/* Inactive in the standalone port. The Godot child owns a private pair of
 * pipes and never opens a listening socket. All words are little-endian. */
typedef struct {
    int32_t screen, focus, popup, level, course, bike, character;
    uint32_t view_flags, view_serial;
    uint16_t frame_limit, vsync;
} RRHDMenu;

typedef struct {
    int32_t id, flags, x, y, w, h, bike, price; /* bit 0 enabled, bit 1 qualified */
    char label[128];
} RRHDChoice;

typedef struct {
    int32_t mode, cash, count, focus, bike, price, place, units;
    char player[64], message[512], status[128];
    RRHDChoice choices[26];
} RRHDPanel;

void rr_hd_start(void);
void rr_hd_open(bool (*race)(void), void (*menu)(RRHDMenu *, RRHDPanel *), void (*view)(unsigned));
void rr_hd_input(void *window);
void rr_hd_send(const void *data, uint32_t bytes);
bool rr_hd_race(void);
void rr_hd_picture(void *renderer, bool overlay);
void rr_hd_movie(const uint32_t *xrgb, uint32_t width, uint32_t height, bool first);

#endif
