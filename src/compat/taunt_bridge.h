#ifndef RR95_TAUNT_BRIDGE_H
#define RR95_TAUNT_BRIDGE_H

#include <stdint.h>

struct Racer;
struct MenuControl;
typedef enum { RR95_TAUNT_KEYBOARD, RR95_TAUNT_STANDARD, RR95_TAUNT_CLASSIC, RR95_TAUNT_SLOTS } RRTauntSlot;
uint8_t rr95_taunt_binding(RRTauntSlot slot);
uint32_t rr95_taunt_poll(uint32_t input);
void rr95_taunt_player(struct Racer *bike, uint32_t input);
void rr95_taunt_remote(struct Racer *bike, uint32_t input);
int rr95_taunt_yaw(void *entity, const void *frame, int yaw);
int rr95_taunt_message(struct MenuControl *control, unsigned message, uintptr_t key, intptr_t param);

#endif
