#!/bin/sh
# micropython_package.sh - makes the C sources in units/fpc/PyEngine/micropython.
#
# Only for whoever changes the version of MicroPython, its configuration
# (port/mpconfigport.h) or port/pasmp.c in a way that adds names (MP_QSTR_*,
# root pointers): the result is in the repository, so that a user needs only
# a C compiler (src/build_micropython.sh). It does what ports/embed of
# MicroPython does: copy the core and add the headers that its Python scripts
# make. Needs git, make, gcc and python3.
#
# Usage: sh src/micropython_package.sh [an existing clone of MicroPython]

set -eu
VERSION=v1.29.0
COMMIT=0fd6c573ea815774668bbb16b8e197c8822368b2
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT="$ROOT/units/fpc/PyEngine/micropython"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
TOP="${1:-}"
if [ -z "$TOP" ]; then
    TOP="$WORK/micropython"
    git clone -q --depth 1 -b "$VERSION" \
        https://github.com/micropython/micropython "$TOP"
fi
TOP=$(cd "$TOP" && pwd)
if [ "$(git -C "$TOP" rev-parse HEAD)" != "$COMMIT" ]; then
    echo "$TOP is not MicroPython $VERSION ($COMMIT)" >&2
    exit 1
fi

mkdir "$WORK/run"
cp "$OUT/port/mpconfigport.h" "$WORK/run/"
make -C "$WORK/run" -f "$OUT/port/package.mk" headers \
    MICROPYTHON_TOP="$TOP" PORT="$OUT/port" BUILD="$WORK/build" > "$WORK/log" 2>&1 ||
    { cat "$WORK/log"; exit 1; }

for d in py genhdr extmod shared lib; do
    rm -rf "${OUT:?}/$d"
done
mkdir -p "$OUT/py" "$OUT/genhdr" "$OUT/extmod" "$OUT/shared/runtime" "$OUT/shared/readline" \
    "$OUT/shared/libc" "$OUT/lib/libm_dbl"
cp "$TOP"/py/*.[ch] "$OUT/py/"
# the few places where the core calls pasmp.c
patch -s -p1 -d "$OUT" < "$OUT/port/core.patch"
# the native code emitters and the parts for other processors
rm -f "$OUT"/py/asm*.c "$OUT"/py/emitn*.c "$OUT"/py/emitinline*.c \
    "$OUT"/py/nlrmips.c "$OUT"/py/nlrpowerpc.c "$OUT"/py/nlrthumb.c \
    "$OUT"/py/nlrxtensa.c "$OUT"/py/nlrrv32.c "$OUT"/py/nlrrv64.c \
    "$OUT"/py/dynruntime.h
for h in moduledefs.h mpversion.h qstrdefs.generated.h root_pointers.h; do
    cp "$WORK/build/genhdr/$h" "$OUT/genhdr/"
done
# the same bytes whenever it is made
sed -i.bak 's/^#define MICROPY_BUILD_DATE .*/#define MICROPY_BUILD_DATE "2026-08-24"/' \
    "$OUT/genhdr/mpversion.h"
rm -f "$OUT/genhdr/mpversion.h.bak"
cp "$TOP/extmod/modplatform.h" "$OUT/extmod/"
cp "$TOP/shared/runtime/gchelper.h" "$TOP/shared/runtime/gchelper_generic.c" \
    "$OUT/shared/runtime/"
cp "$TOP/shared/readline/readline.h" "$OUT/shared/readline/"
cp "$TOP/shared/libc/string0.c" "$OUT/shared/libc/"
cp "$TOP"/lib/libm_dbl/*.[ch] "$TOP/lib/libm_dbl/README" "$OUT/lib/libm_dbl/"
rm -f "$OUT/lib/libm_dbl/thumb_vfp_sqrt.c" "$OUT/lib/libm_dbl/copysign.c"
cp "$TOP/LICENSE" "$OUT/LICENSE"
echo "MicroPython $VERSION: $(find "$OUT" -name '*.[ch]' | wc -l) files in $OUT"
