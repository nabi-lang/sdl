#!/bin/sh
# Build SDL3 from source for this host and pack it as a native archive:
# native/sdl3-<version>-<target>.tgz, and native/sdl3.nabion naming every
# archive found there. Usage: tools/native.sh [work dir]
#
# The archive holds lib/ (the shared library, its install name or soname
# the file the executable loads) and LICENSE.txt. SDL_CMAKE_ARGS go to
# cmake: a release build has every backend's headers installed (X11 and
# its extensions, Wayland, ALSA/PulseAudio/PipeWire, udev, dbus); a test
# box may turn the missing ones off (-DSDL_X11_XCURSOR=OFF ..).
set -eu

cd "$(dirname "$0")/.."
root=$PWD
version=3.4.22
work=${1:-$root/target/native}
mkdir -p "$work" native

case $(uname -s)-$(uname -m) in
Darwin-arm64) target=aarch64-apple-darwin ;;
Linux-x86_64) target=x86_64-unknown-linux-gnu ;;
Linux-aarch64) target=aarch64-unknown-linux-gnu ;;
*) echo "native.sh: unsupported host $(uname -s)-$(uname -m)" >&2; exit 1 ;;
esac

src=$work/SDL-$version
if [ ! -d "$src" ]; then
	git clone -q --depth 1 -b "release-$version" https://github.com/libsdl-org/SDL "$src"
fi
cmake -S "$src" -B "$work/build-$target" -G Ninja -DCMAKE_BUILD_TYPE=Release \
	-DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF \
	-DCMAKE_INSTALL_PREFIX="$work/install-$target" -DCMAKE_INSTALL_NAME_DIR=@rpath ${SDL_CMAKE_ARGS:-} >/dev/null
cmake --build "$work/build-$target" >/dev/null
cmake --install "$work/build-$target" >/dev/null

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
esac
tgz=sdl3-$version-$target.tgz
(cd "$stage" && tar czf "$root/native/$tgz" LICENSE.txt lib)
sum=$(shasum -a 256 "native/$tgz" | cut -d' ' -f1)
printf '%s %s %s\n' "$target" "$sum" "$runtime" >"native/$target.sum"

# The Native file lists every target packed so far.
{
	printf 'Native {\n    name: "sdl3",\n    version: "%s",\n    deps: {},\n    targets: {\n' "$version"
	for f in native/*.sum; do
		read -r t s r <"$f"
		printf '        "%s": Artifact { url: "sdl3-%s-%s.tgz", sha256: "%s", links: { "SDL3": "dylib" }, runtime: ["%s"] },\n' \
			"$t" "$version" "$t" "$s" "$r"
	done
	printf '    },\n    yanked: false,\n}\n'
} >native/sdl3.nabion
echo "native/sdl3.nabion sha256 $(shasum -a 256 native/sdl3.nabion | cut -d' ' -f1)"
