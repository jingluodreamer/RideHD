#ifndef RR95_MAC_FILM_H
#define RR95_MAC_FILM_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

void rr_film_prepare(void);
bool rr_film_frame(const uint32_t *pixels, uint32_t rows, bool first, void (*send)(const void *, size_t));

#endif
