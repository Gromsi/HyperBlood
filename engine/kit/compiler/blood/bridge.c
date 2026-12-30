// Memory for the heap of the game. On the web it comes from the module's own memory, elsewhere from the system.
#include <stddef.h>
#include <stdint.h>
#ifdef __wasm__
extern void *blood_alloc(size_t size, size_t align);
extern void blood_free(void *at, size_t size);
uint64_t ubh_memory(uint64_t bytes) { return (uint64_t)(uintptr_t)blood_alloc((size_t)bytes, 16); }
void ubh_give_back(uint64_t at, uint64_t bytes) { blood_free((void *)(uintptr_t)at, (size_t)bytes); }
#else
#include <stdlib.h>
uint64_t ubh_memory(uint64_t bytes) { void *p = NULL; return posix_memalign(&p, 16, (size_t)bytes) == 0 ? (uint64_t)(uintptr_t)p : 0; }
void ubh_give_back(uint64_t at, uint64_t bytes) { (void)bytes; free((void *)(uintptr_t)at); }
#endif
