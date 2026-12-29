#ifndef RR95_HD_INPUT_H
#define RR95_HD_INPUT_H

#include "../compat/taunt_bridge.h"

enum { HD_DISMOUNT = 8, HD_SWING = 5 };

static const BYTE rr95_hd_keys[] = {'W', 'S', 'A', 0, 0, 'J', 0, 0, 0, 'D'};

/* A fallback only applies to the original assignment. A configured action
 * or taunt owns its key. The stock D binding is reserved for Shift+D. */
static inline BYTE rr95_hd_alias(int slot, const BYTE *bindings, const BYTE *map)
{
    static const BYTE original[] = {VK_UP, VK_DOWN, VK_LEFT, 0, 0, VK_INSERT, 0, 0, 0, VK_RIGHT};
    if (slot < 0 || slot >= (int)sizeof rr95_hd_keys || !rr95_hd_keys[slot]) return 0;
    BYTE code = map[rr95_hd_keys[slot]];
    if (!code || bindings[slot * 2 + 1] != map[original[slot]] ||
        code == rr95_taunt_binding(RR95_TAUNT_KEYBOARD)) return 0;
    for (int i = 0; i < CONTROL_BINDING_COUNT; ++i) {
        if (i == HD_DISMOUNT && rr95_hd_keys[slot] == 'D') continue;
        if (bindings[i * 2 + 1] == code) return 0;
    }
    return rr95_hd_keys[slot];
}
#endif
