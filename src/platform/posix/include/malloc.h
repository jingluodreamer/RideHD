#pragma once
#if defined(__APPLE__)
#include <stdlib.h>
#include <malloc/malloc.h>
#else
#include_next <malloc.h>
#endif
