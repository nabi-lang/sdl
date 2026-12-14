#!/bin/sh
# Regenerate src/sys/<target>.nabi and c/shim/<target>.c from the SDL3 headers in
# include/. Usage: tools/bindgen.sh [target..]
#
#   NABI     the nabi to run (default: nabi)
#   SYSROOT  a directory holding <target>/sysroot for cross targets
#            (default: the toolchain's own)
#
# The toolchain has no MSVC headers, so x86_64-pc-windows-msvc is made
# on Windows (Git Bash), where nabi finds Visual Studio's.
set -eu

cd "$(dirname "$0")/.."
NABI=${NABI:-nabi}
host=$("$NABI" --version --verbose 2>/dev/null | sed -n 's/^host: *//p')
targets=${*:-aarch64-apple-darwin x86_64-unknown-linux-gnu aarch64-unknown-linux-gnu x86_64-pc-windows-msvc}

for t in $targets; do
	out=src/sys/$(echo "$t" | tr - _).nabi
	set -- -Iinclude
	case $t in
	"$host" | *-apple-darwin) ;;
	*-windows-msvc)
		echo "bindgen.sh: skipping $t: run it on Windows" >&2
		continue
		;;
	*) [ -z "${SYSROOT:-}" ] || set -- "$@" --sysroot "$SYSROOT/$t/sysroot" ;;
	esac
	# Window positions and the macros the functions take as `int`.
	# Scancodes 400-500 are SDL's to hand out at run time, so
	# SDL_Scancode stays an integer. _m_prefetch is SDL's stand-in for
	# an intrinsic clang on Windows lacks, not SDL API.
	"$NABI" bindgen include/SDL3/SDL.h --target "$t" -o "$out" \
		--c-shim "c/shim/$t.c" \
		--block-header 'SDL3/SDL_oldnames.h' \
		--int-enum SDL_Scancode \
		--block _m_prefetch \
		--const-type 'SDL_WINDOWPOS_*=c_int' \
		--const-type 'SDL_BUTTON_LEFT=u8' --const-type 'SDL_BUTTON_MIDDLE=u8' \
		--const-type 'SDL_BUTTON_RIGHT=u8' --const-type 'SDL_BUTTON_X?=u8' \
		-- "$@"
done
