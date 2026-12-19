# sdl

[SDL3](https://libsdl.org) for Nabi: a window to draw in, keyboard, mouse
and gamepad events as a sum type, gamepads, and timing. `sdl::sys` is the
whole SDL3 3.4 API as `nabi bindgen` writes it, for what the safe layer
does not cover.

## Add it

```sh
nabi add sdl
```

Needs Nabi 0.2.2 or later. The SDL3 shared library comes with the
package (a native archive per target) and is copied next to your
executable. Targets: aarch64-apple-darwin, x86_64-unknown-linux-gnu,
aarch64-unknown-linux-gnu, x86_64-pc-windows-msvc. On wasm the package
builds empty: put code that uses it under
`#[cfg(not(target_family = "wasm"))]`.

## Usage

```nabi norun
fn main() throws {
    using ctx = try sdl::init(sdl::INIT_VIDEO | sdl::INIT_GAMEPAD),
          window = try sdl::Window::new("demo", 800, 600, sdl::WINDOW_RESIZABLE) {
        let running = true;
        while running {
            for e in sdl::poll_events() {
                match e {
                    _: sdl::Quit => running = false,
                    k: sdl::Key => if k.down && k.key == sdl::KEY_ESCAPE { running = false; },
                    m: sdl::MouseMotion => println(f"mouse at {m.x},{m.y}"),
                    g: sdl::GamepadAdded => println(f"gamepad {g.id}"),
                    _ => {},
                }
            }
            sdl::delay_ns(16000000);
        }
    }
}
```

- `init(flags)` starts SDL; the `Sdl` it returns shuts it down when
  dropped.
- `Window` makes, sizes, titles and destroys a window. `native()` gives
  the handle a GPU surface is made from: the `CAMetalLayer` on macOS
  (the window's Metal view), the X11 display and window or the Wayland
  display and surface on Linux, the `HWND` on Windows. The `webgpu`
  package takes the window directly.
- `poll_event` and `poll_events` decode `SDL_Event` into `Event`, a sum
  of `Quit`, `Key`, `MouseMotion`, `MouseButton`, `MouseWheel`,
  `WindowResized`, `GamepadAdded`, `GamepadRemoved`, `GamepadButton`,
  `GamepadAxis` and `Other` (anything else, by its `SDL_EventType`).
- `Gamepad::open(id)` reads a gamepad's axes and buttons and rumbles it;
  `gamepads()` lists the connected ones. Buttons and axes are `PadButton`
  and `PadAxis`, SDL's `SDL_GamepadButton` and `SDL_GamepadAxis` enums.
- `ticks_ns`, `performance_counter`, `delay_ns` keep time.

SDL's video and event functions belong to the main thread, so `Sdl`,
`Window` and `Gamepad` are `!Send`.

`examples/input` prints a window's input events.

## Regenerating the bindings

`tools/bindgen.sh` writes `src/sys/<target>.nabi` and `c/shim/<target>.c`
(C wrappers of SDL's `static inline` functions) from `include/SDL3`. C
enums are Nabi enums, except `SDL_Scancode`, an integer since SDL hands
out scancodes at run time. The Windows file needs the MSVC headers, so
it is made on Windows.
`tools/native.sh` builds SDL3 from source for this host and packs the
native archive in `native/`. A `native-sdl3-v<version>` tag makes the
release workflow (`.github/workflows/native.yml`) build every target's
archive, attach them to a GitHub release and publish the native package
`sdl3` to packages.nabi-lang.org.

## License

Licensed under either of [MIT](LICENSE-MIT) or [Apache-2.0](LICENSE-APACHE), at
your option. SDL3 and its headers in `include/` are under the zlib
license; see [THIRD-PARTY-NOTICES](THIRD-PARTY-NOTICES).
