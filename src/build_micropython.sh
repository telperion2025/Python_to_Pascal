#!/bin/sh
# build_micropython.sh - compiles MicroPython for the unit MicroPyEngine.
#
# Makes units/fpc/PyEngine/lib/<cpu>-<os>/micropython.o, one object file that
# Free Pascal links into each program that uses MicroPyEngine. It needs only
# a C compiler: gcc or clang on Linux and macOS, MinGW-w64 gcc on Windows (in
# Git Bash). The file refers to nothing outside itself, the C library
# included, and shows only the names that begin with pasmp_, so a finished
# program needs no further files.
#
# CC, OBJCOPY  the tools (default: gcc, or cc; objcopy)
# TARGET       x86_64-linux, aarch64-linux, x86_64-win64, aarch64-darwin,
#              x86_64-darwin (default: the one CC compiles for)
# CFLAGS_EXTRA more options for the compiler

set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SRC="$ROOT/units/fpc/PyEngine/micropython"
CC="${CC:-$(command -v gcc || command -v cc || true)}"
if [ -z "$CC" ]; then
    echo "build_micropython.sh: no C compiler (gcc or cc) found" >&2
    exit 1
fi
MACHINE=$("$CC" -dumpmachine)
if [ -z "${TARGET:-}" ]; then
    case "$MACHINE" in
        x86_64*linux*) TARGET=x86_64-linux ;;
        aarch64*linux*) TARGET=aarch64-linux ;;
        x86_64*mingw*|x86_64*windows-gnu*) TARGET=x86_64-win64 ;;
        aarch64*darwin*|arm64*darwin*) TARGET=aarch64-darwin ;;
        x86_64*darwin*) TARGET=x86_64-darwin ;;
        *) echo "build_micropython.sh: $MACHINE is not supported" >&2; exit 1 ;;
    esac
fi
OUT="$ROOT/units/fpc/PyEngine/lib/$TARGET"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# -fno-builtin: the C library functions are those of shared/libc and
# lib/libm_dbl, which the compiler must not turn into calls of themselves
FLAGS="-std=gnu99 -O2 -DNDEBUG -fno-builtin -fno-strict-aliasing
 -fno-common -fno-stack-protector -fno-asynchronous-unwind-tables
 -ffp-contract=off -Wno-all -Werror=implicit-function-declaration
 ${CFLAGS_EXTRA:-}"
LINK=
case "$TARGET" in
    *-linux) FLAGS="$FLAGS -fPIC -fvisibility=hidden -U_FORTIFY_SOURCE" ;;
    # no .refptr sections, which only the linker of MinGW knows; and one
    # section of each kind (-flto), because the linker of Free Pascal takes
    # the symbol of a section for its start, which it is not after a merge
    *-win64)
        FLAGS="$FLAGS -mcmodel=small -flto"
        LINK="-O2 -mcmodel=small -fno-builtin -flto -flto-partition=one"
        LINK="$LINK -flinker-output=nolto-rel" ;;
esac

cd "$SRC"
JOBS=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)
for f in py/*.c shared/*/*.c port/*.c lib/libm_dbl/*.c; do
    echo "$f"
done | xargs -P "$JOBS" -n 8 sh -c '
    cc=$1; work=$2; flags=$3; shift 3
    for f in "$@"; do
        # the non-local jumps are machine code that must stay as it is
        # and the text of a float is made by pasmp.c, in the exact way
        case "$f" in
            py/nlr*) own=-fno-lto ;;
            py/mpprint.c) own=-Dmp_format_float=port_format_float ;;
            *) own= ;;
        esac
        "$cc" $flags $own -Iport/include -I. -Iport -c "$f" \
            -o "$work/$(echo "$f" | tr "/" "_").o" || exit 255
    done' sh "$CC" "$WORK" "$FLAGS"

mkdir -p "$OUT"
rm -f "$OUT/micropython.o"
case "$TARGET" in
    *-darwin)
        ld -r -exported_symbol '_pasmp_*' -o "$OUT/micropython.o" "$WORK"/*.o ;;
    *)
        # libgcc has the stack probe of Windows
        "$CC" -r -nostdlib $LINK -o "$WORK/all.obj" "$WORK"/*.o -lgcc
        "${OBJCOPY:-objcopy}" --strip-debug --strip-unneeded --wildcard \
            --strip-symbol=_pei386_runtime_relocator --strip-symbol=atoi \
            --keep-global-symbol='pasmp_*' "$WORK/all.obj" "$OUT/micropython.o" ;;
esac
echo "built $OUT/micropython.o ($(wc -c < "$OUT/micropython.o" | tr -d ' ') bytes)"
