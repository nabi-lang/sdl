#!/bin/sh
# Build SDL3 from source for this host and pack it as a native archive:
# native/sdl3-<version>-<target>.tgz, and native/sdl3.nabion naming every
# archive found there. Usage: tools/native.sh [work dir]
#
# tools/native.sh --index <url> only writes native/sdl3.nabion, from the
# native/*.sum files of every target, its archives under <url>/: the
# Native file the registry takes.
#
# The archive holds lib/ (the shared library, its install name or soname
# the file the executable loads) and LICENSE.txt; on Windows lib/ has the
# import library SDL3.lib the executable links and bin/ the DLL it loads.
# SDL_CMAKE_ARGS go to cmake: a release build has every backend's headers
# installed (X11 and its extensions, Wayland, ALSA/PulseAudio/PipeWire,
# udev, dbus); a test box may turn the missing ones off
# (-DSDL_X11_XCURSOR=OFF ..). NATIVE_TARGET names the target when the
# host does not tell it (Git Bash on Windows on ARM is an x86_64 program).
set -eu

cd "$(dirname "$0")/.."
root=$PWD
version=3.4.22

# The Native file lists every target packed so far.
index() {
	{
		printf 'Native {\n    name: "sdl3",\n    version: "%s",\n    deps: {},\n    targets: {\n' "$version"
		for f in native/*.sum; do
			read -r t s r <"$f"
			printf '        "%s": Artifact { url: "%ssdl3-%s-%s.tgz", sha256: "%s", links: { "SDL3": "dylib" }, runtime: ["%s"] },\n' \
				"$t" "$1" "$version" "$t" "$s" "$r"
		done
		printf '    },\n    yanked: false,\n}\n'
	} >native/sdl3.nabion
	echo "native/sdl3.nabion sha256 $(sha256 native/sdl3.nabion)"
}

# Git Bash has sha256sum but no shasum; macOS the other way round.
sha256() {
	if command -v sha256sum >/dev/null; then
		sha256sum "$1" | cut -d' ' -f1
	else
		shasum -a 256 "$1" | cut -d' ' -f1
	fi
}

if [ "${1-}" = --index ]; then
	index "${2:?usage: tools/native.sh --index <url>}/"
	exit
fi
work=${1:-$root/target/native}
mkdir -p "$work" native

target=${NATIVE_TARGET-}
if [ -z "$target" ]; then
	case $(uname -s)-$(uname -m) in
	Darwin-arm64) target=aarch64-apple-darwin ;;
	Linux-x86_64) target=x86_64-unknown-linux-gnu ;;
	Linux-aarch64) target=aarch64-unknown-linux-gnu ;;
	MINGW*-x86_64 | MSYS*-x86_64) target=x86_64-pc-windows-msvc ;;
	MINGW*-aarch64 | MSYS*-aarch64) target=aarch64-pc-windows-msvc ;;
	*) echo "native.sh: unsupported host $(uname -s)-$(uname -m)" >&2; exit 1 ;;
	esac
fi

# Windows: MSVC through CMake's Visual Studio generator, which needs no
# developer prompt; cmake wants C:/ paths, not Git Bash's /c/. macOS:
# the oldest release Nabi's aarch64-apple-darwin programs run on.
case $target in
x86_64-pc-windows-msvc) work=$(cygpath -m "$work"); set -- -A x64 ;;
aarch64-pc-windows-msvc) work=$(cygpath -m "$work"); set -- -A ARM64 ;;
*-apple-darwin)
	export MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-11.0}
	set -- -G Ninja -DCMAKE_INSTALL_NAME_DIR=@rpath
	;;
# Red Hat's GNUInstallDirs would install to lib64.
*-linux-*) set -- -G Ninja -DCMAKE_INSTALL_LIBDIR=lib ;;
*) echo "native.sh: unsupported target $target" >&2; exit 1 ;;
esac

src=$work/SDL-$version
if [ ! -d "$src" ]; then
	git clone -q --depth 1 -b "release-$version" https://github.com/libsdl-org/SDL "$src"
fi
cmake -S "$src" -B "$work/build-$target" "$@" -DCMAKE_BUILD_TYPE=Release \
	-DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF \
	-DCMAKE_INSTALL_PREFIX="$work/install-$target" ${SDL_CMAKE_ARGS:-} >/dev/null
cmake --build "$work/build-$target" --config Release >/dev/null
cmake --install "$work/build-$target" --config Release >/dev/null

stage=$work/stage-$target
rm -rf "$stage"
mkdir -p "$stage/lib"
cp "$src/LICENSE.txt" "$stage/"
case $target in
*-apple-darwin)
	cp "$work/install-$target/lib/libSDL3.0.dylib" "$stage/lib/"
	ln -s libSDL3.0.dylib "$stage/lib/libSDL3.dylib"
	runtime=lib/libSDL3.0.dylib
	;;
*-linux-*)
	so=$(cd "$work/install-$target/lib" && ls libSDL3.so.0.* | head -1)
	cp "$work/install-$target/lib/$so" "$stage/lib/libSDL3.so.0"
	ln -s libSDL3.so.0 "$stage/lib/libSDL3.so"
	runtime=lib/libSDL3.so.0
	;;
*-windows-msvc)
	mkdir -p "$stage/bin"
	cp "$work/install-$target/lib/SDL3.lib" "$stage/lib/"
	cp "$work/install-$target/bin/SDL3.dll" "$stage/bin/"
	runtime=bin/SDL3.dll
	;;
esac
tgz=sdl3-$version-$target.tgz
(cd "$stage" && tar czf "$root/native/$tgz" LICENSE.txt lib $(ls -d bin 2>/dev/null))
sum=$(sha256 "native/$tgz")
printf '%s %s %s\n' "$target" "$sum" "$runtime" >"native/$target.sum"

index ""
