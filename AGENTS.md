# AGENTS.md

A small game written in Odin using raylib (`import rl "bindings/raylib"`).

## Build

- `make` builds `./little-phase-backyard` (desktop); `make run` builds and runs it.
- `make web` builds a single self-contained `build/web/index.html` (open it directly, no server needed).
- `odin check .` type-checks without building. Run it after every change. Also run `odin check . -target:js_wasm32` when touching code the web build compiles.
- `make clean` removes the game builds (desktop and web). `make clean-deps` removes the built libraries too. `make clean-all` does both.
- The web build has no assets and no filesystem: `main.odin` skips the model on web (`WEB` constant), and the frame loop runs through `emscripten_set_main_loop`. Embedded assets (`#load`) are the plan.

## Dependencies (`deps/`, git submodules)

Everything we build comes from source into `build/<target>/lib/`; no prebuilt binaries are tracked (`*.a`, `build/` are gitignored).

- `deps/raylib`: our patches live as commits on the local branch `lpb`, based on tag 6.2 (remote `upstream` = raysan5/raylib). Rebase `lpb` onto a new tag to upgrade. The branch is not published yet; once it has commits on top of 6.2 the submodule URL in `.gitmodules` must point at a repo we can push to, or fresh clones will fail.
- `deps/emsdk`: emscripten, pinned at 7.0.5. The Makefile installs it and runs `emsdk activate` only to generate `deps/emsdk/.emscripten`; `emcc` is called by path, so there is no PATH or `source emsdk_env.sh` setup.
- **Any change to raylib's API in the fork must be mirrored in `bindings/raylib` in the same change**, and `bindings/raylib` must match the raylib version in `deps/raylib`. Diff the exported `RLAPI` declarations in `src/raylib.h` between versions when upgrading.
- Odin's own `vendor:raylib` must not be imported: it links a second, different raylib.
- raygui is deliberately not included (it is a separate repo, and would need its own submodule and build if wanted).

## Raylib API: use the bindings, not memory

The Odin bindings in `bindings/raylib/` (tracked in this repo, matching the raylib in `deps/raylib`) are the ground truth. Don't answer raylib questions from memory or the web, because the Odin API is different from the C API.

- `bindings/raylib/raylib.odin`: core (window, input, drawing, textures, audio, types, enums, colours)
- `raymath.odin`: vector/matrix/quaternion maths (`Vector2Normalize`, ...)
- `easings.odin`: tweening functions
- `rlgl/rlgl.odin`: low-level GL layer (imported separately as `rlgl`)

Each procedure is declared on one line with a short comment describing it. Types and enums have a comment on each field or member. Look symbols up with grep, e.g. `grep -rn "DrawTexturePro" bindings/raylib`, and start every raylib question that way.

### Odin vs C raylib

- Flags are `bit_set`s of enums, not OR'd integers. `ConfigFlags` is `bit_set[ConfigFlag]`:
  `rl.SetConfigFlags({.WINDOW_RESIZABLE, .MSAA_4X_HINT})`, not `FLAG_WINDOW_RESIZABLE | FLAG_MSAA_4X_HINT`.
  Enum members drop the C prefix (`FLAG_VSYNC_HINT` → `.VSYNC_HINT`, `KEY_SPACE` → `.SPACE`).
- Look up the type a proc takes (`ConfigFlags`) as well as its element enum (`ConfigFlag`).
- `Vector2`/`Vector3`/`Vector4` are arrays (`[2]f32` etc.), so `+`, `-` and `*` work on them directly.
  `Color` is `distinct [4]u8`.
- Strings passed to raylib are `cstring`. Literals convert automatically. Convert runtime `string`s with
  `strings.clone_to_cstring` (or `fmt.ctprintf` for formatted text).
- Multi-pointers (`[^]T`) are C arrays. Pass `raw_data(slice)` and a length.
- rlgl drops the `rl` prefix: C `rlPushMatrix()` is `rlgl.PushMatrix()`.
- Pair begin/end calls with `defer` (`rl.BeginDrawing(); defer rl.EndDrawing()`).

## Odin core library

The source is at `/usr/lib64/odin/core/` (e.g. `core/fmt`, `core/strings`, `core/math/linalg`). Find things with `grep -rn "Name ::" /usr/lib64/odin/core/<pkg>`.
