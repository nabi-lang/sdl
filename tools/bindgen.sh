#!/bin/sh
# Regenerate src/sys/<target>.nabi and c/shim.c from the SDL3 headers in
# include/. Usage: tools/bindgen.sh [target..]
#
#   NABI     the nabi to run (default: nabi)
#   SYSROOT  a directory holding <target>/sysroot for cross targets
#            (default: the toolchain's lib/nabi/targets)
set -eu

cd "$(dirname "$0")/.."
NABI=${NABI:-nabi}
if [ -z "${SYSROOT:-}" ]; then
	SYSROOT=$(dirname "$(dirname "$(command -v "$NABI")")")/lib/nabi/targets
fi
host=$("$NABI" --version --verbose 2>/dev/null | sed -n 's/^host: //p')
targets=${*:-aarch64-apple-darwin x86_64-unknown-linux-gnu aarch64-unknown-linux-gnu}

for t in $targets; do
	out=src/sys/$(echo "$t" | tr - _).nabi
	set -- -Iinclude
	case $t in
	*-apple-darwin) ;;
	"$host") ;;
	*) set -- "$@" --sysroot "$SYSROOT/$t/sysroot" ;;
	esac
	# Window positions and the macros the functions take as `int`.
	"$NABI" bindgen include/SDL3/SDL.h --target "$t" -o "$out" \
		--c-shim c/shim.c \
		--block-header 'SDL3/SDL_oldnames.h' \
		--const-type 'SDL_WINDOWPOS_*=c_int' \
		--const-type 'SDL_BUTTON_LEFT=u8' --const-type 'SDL_BUTTON_MIDDLE=u8' \
		--const-type 'SDL_BUTTON_RIGHT=u8' --const-type 'SDL_BUTTON_X?=u8' \
		-- "$@"
	sed -i.bak "1s,^// ,//! ," "$out" && rm "$out.bak"
done
