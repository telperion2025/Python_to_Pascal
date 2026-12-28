// Configuration of MicroPython for the unit MicroPyEngine (see pasmp.c).
// The build turns this and the core into units/fpc/PyEngine/micropython.

#include <stdint.h>
#include <stddef.h>

#define MICROPY_CONFIG_ROM_LEVEL            (MICROPY_CONFIG_ROM_LEVEL_FULL_FEATURES)

typedef long long mp_off_t;

// ---- the core ----
#define MICROPY_ENABLE_COMPILER             (1)
#define MICROPY_ENABLE_GC                   (1)
#define MICROPY_ENABLE_FINALISER            (1)
#define MICROPY_GC_SPLIT_HEAP               (1)
#define MICROPY_GC_SPLIT_HEAP_AUTO          (1)
#define MICROPY_STACK_CHECK                 (1)
#define MICROPY_KBD_EXCEPTION               (1)
#define MICROPY_LONGINT_IMPL                (MICROPY_LONGINT_IMPL_MPZ)
#define MICROPY_FLOAT_IMPL                  (MICROPY_FLOAT_IMPL_DOUBLE)
#define MICROPY_FLOAT_USE_NATIVE_FLT16      (0)
#define MICROPY_FLOAT_HIGH_QUALITY_HASH     (1)
#define MICROPY_ERROR_REPORTING             (MICROPY_ERROR_REPORTING_DETAILED)
#define MICROPY_OPT_COMPUTED_GOTO           (1)
#define MICROPY_QSTR_BYTES_IN_HASH          (2)
#define MICROPY_ALLOC_PATH_MAX              (4096)
#define MICROPY_USE_INTERNAL_PRINTF         (0)
#define MICROPY_USE_INTERNAL_ERRNO          (1)
#define MICROPY_PERSISTENT_CODE_LOAD        (0)
#define MICROPY_HELPER_REPL                 (0)
#define MICROPY_ENABLE_SCHEDULER            (1)

// ---- built-in names and the modules of the core ----
#define MICROPY_ENABLE_EXTERNAL_IMPORT      (1)
#define mp_builtin___import__               pasmp_import
#define MICROPY_PY_BUILTINS_HELP            (0)
#define MICROPY_PY_BUILTINS_RANGE_BINOP     (1)
#define MICROPY_PY_ALL_INPLACE_SPECIAL_METHODS (1)
#define MICROPY_PY_COLLECTIONS_NAMEDTUPLE__ASDICT (1)
#define MICROPY_PY_SYS_GETSIZEOF            (0)
#define MICROPY_PY_SYS_PS1_PS2              (0)
#define MICROPY_PY_SYS_STDIO_BUFFER         (0)
#define MICROPY_PY_SYS_EXC_INFO             (1)
#if defined(_WIN32)
#define MICROPY_PY_SYS_PLATFORM             "win32"
#elif defined(__APPLE__)
#define MICROPY_PY_SYS_PLATFORM             "darwin"
#else
#define MICROPY_PY_SYS_PLATFORM             "linux"
#endif

// ---- modules of extmod: the units of this library take their place ----
#define MICROPY_PY_ASYNCIO                  (0)
#define MICROPY_PY_BINASCII                 (0)
#define MICROPY_PY_DEFLATE                  (0)
#define MICROPY_PY_FRAMEBUF                 (0)
#define MICROPY_PY_HASHLIB                  (0)
#define MICROPY_PY_HEAPQ                    (0)
#define MICROPY_PY_JSON                     (0)
#define MICROPY_PY_OS                       (0)
#define MICROPY_PY_PLATFORM                 (0)
#define MICROPY_PY_RANDOM                   (0)
#define MICROPY_PY_RE                       (0)
#define MICROPY_PY_SELECT                   (0)
#define MICROPY_PY_TIME                     (0)
#define MICROPY_PY_UCTYPES                  (0)
#define MICROPY_PY_VFS                      (0)

// ---- what the program supplies, through pasmp.c ----
void *pasmp_alloc_heap(size_t size);
void pasmp_free_heap(void *p);
void pasmp_write(int fd, const char *str, size_t len);
#define MP_PLAT_ALLOC_HEAP(size)            pasmp_alloc_heap(size)
#define MP_PLAT_FREE_HEAP(p)                pasmp_free_heap(p)
#define MP_PLAT_PRINT_STRN(str, len)        pasmp_write(1, str, len)
#define MICROPY_MPHALPORT_H                 "mphalport.h"

#define MP_STATE_PORT MP_STATE_VM

#ifndef alloca
#define alloca(n) __builtin_alloca(n)
#endif
#define MP_SSIZE_MAX PTRDIFF_MAX
