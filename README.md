# sdl

[SDL3](https://libsdl.org) for Nabi: a window to draw in, 2D drawing and
textures, sound, keyboard, mouse and gamepad events as a sum type,
gamepads, and timing. `sdl::sys` is the whole SDL3 3.4 API as
`nabi bindgen` writes it, for what the safe layer does not cover.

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

A pixel screen and its sound, sixty times a second:

```nabi norun
fn main() throws {
    using ctx = try sdl::init(sdl::INIT_VIDEO | sdl::INIT_AUDIO),
          window = try sdl::Window::new("screen", 640, 576, 0),
          ren = try sdl::Renderer::new(window),
          picture = try sdl::Texture::new(ren, 160, 144, sdl::PIXEL_XRGB),
          out = try sdl::AudioOut::<i16>::open(48000, 1) {
        let screen: [u32; 23040] = [0x336699; 23040];
        let sound: List<i16> = [];
        for i in 0..800 { sound.push(if i % 200 < 100 { 1000 } else { -1000 }); }
        picture.set_scale_mode(sdl::SCALE_NEAREST);
        try out.play();
        let clock = sdl::FrameClock::new(60.0);
        while !sdl::is_held(sdl::KEY_ESCAPE) {
            _ = sdl::poll_events();
            if out.queued() < 2400 { try out.put(sound); }
            try picture.update(screen);
            ren.draw(picture);
            ren.present();
            _ = clock.wait();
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
- `Renderer` draws into a window: `clear`, `fill`, `outline`, `line`,
  debug `text`, and textures whole (`draw`), at a place (`draw_at`) or in
  part (`draw_part`). `set_logical_size` fits a fixed size to the window
  (`FIT_INTEGER` keeps pixels square). `present` shows the frame.
- `Texture` holds `u32` pixels, `PIXEL_XRGB` (opaque) or `PIXEL_ARGB`
  (blended); `update` takes a list, a slice or an array of them.
- `AudioOut<i16>` and `AudioOut<f32>` play the samples `put` in them;
  `queued` tells how many frames wait.
- `poll_event` and `poll_events` decode `SDL_Event` into `Event`, a sum
  of `Quit`, `Key`, `MouseMotion`, `MouseButton`, `MouseWheel`,
  `WindowResized`, `GamepadAdded`, `GamepadRemoved`, `GamepadButton`,
  `GamepadAxis` and `Other` (anything else, by its `SDL_EventType`).
- `Gamepad::open(id)` reads a gamepad's axes and buttons and rumbles it;
  `gamepads()` lists the connected ones. Buttons and axes are `PadButton`
  and `PadAxis`, SDL's `SDL_GamepadButton` and `SDL_GamepadAxis` enums.
- `is_held(key)` tells whether a key is down now; `key('z')` is the
  keycode of a letter.
- `ticks_ns`, `performance_counter`, `delay_ns` keep time, and
  `FrameClock` paces a loop.

SDL's video and event functions belong to the main thread, so `Sdl`,
`Window`, `Renderer`, `Texture`, `AudioOut` and `Gamepad` are `!Send`.

`examples/input` prints a window's input events; `examples/screen` is a
pixel screen with a tone and keys.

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
