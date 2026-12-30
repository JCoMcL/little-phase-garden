# AGENTS.md

A game written in Odin using raylib (`import rl "bindings/raylib"`).

## Build

- `make` builds `./little-phase-garden` (desktop); `make run` builds and runs it.
- `make web` builds a single self-contained `build/web/index.html`.
- `odin check .` type-checks without building. Run it after every change. Also run `odin check . -target:js_wasm32` when touching code the web build compiles.
- `make clean` removes the game builds (desktop and web). `make clean-deps` removes the built libraries too. `make clean-all` does both.

## Git

- Commit directly onto the current branch unless told otherwise.

## Dependencies (`deps/`, git submodules)

Everything we build comes from source into `build/<target>/lib/`; no prebuilt binaries are tracked (`*.a`, `build/` are gitignored).

- `deps/raylib`: our patches live as commits on the local branch, based on tag 6.2.
- `deps/emsdk`: emscripten, pinned at 7.0.5. The Makefile installs it and runs `emsdk activate` only to generate `deps/emsdk/.emscripten`; `emcc` is called by path, so there is no PATH or `source emsdk_env.sh` setup.
- **Any change to raylib's API in the fork must be mirrored in `bindings/raylib` in the same change**, and `bindings/raylib` must match the raylib version in `deps/raylib`. Diff the exported `RLAPI` declarations in `src/raylib.h` between versions when upgrading.
- Odin's own `vendor:raylib` must not be imported: it links a second, different raylib.
- raygui is deliberately not included (it is a separate repo, and would need its own submodule and build if wanted).
- Any new libraries that need to be added should be done in this way too. That means; add it as a submodule, check out the appropriate commits, make additional commits ontop, build, and add the build steps to the makefile. Then if neccesary, add Odin bindings.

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

The source is at `[odin root]/core/` (e.g. `core/fmt`, `core/strings`, `core/math/linalg`). Find things with `grep -rn "Name ::" [odin root]/core/<pkg>`.
odin root can be found with the command `odin root` (usually /usr/lib64/odin)

## Code Style

### Separation
When creating a new module (note that we use the word "module" loosely to main a connected set of features. Not to be confusd with a "package", which has a specific meaning in Odin), the first thing to consider is how much it should be separated. There are 3 tiers of separation:

#### 1: `main.odin`
This is the root of the program, it handles the initialization, the loops. Its role is mainly to call code declared in other places, rather than to provide shared library code for other modules to use.

Things that may make code a good candidate for this tier include:
- The addition is small and not relevant anywhere else.
- It doesn't effect anything outside of `main.odin`.
- It's just a couple of lines, calling code from elsewhere, such as the `init` `update` or `draw` procedures from other modules.
- It's high-level, simple code which doesn't contain much complexity

#### 2: `package game`
Code outside of `main.odin` belonging to the `game` is drectly relevant in some way to many aspects to how the game works, while not being super relevant outside of the game. It may also use constructs from other

Things that make code a good candidate for this tier include:
- It provides useful abstractions, but still encodes a lot of information about how the game works.
- Large parts of it could be made `@(private="file)`.
- It uses other game-specific constructs from `package game` such as `Tile` or `Character`.

##### Examples include:
input.odin:
This provides a lot of useful abstractions for dealing with input, but unavoidably encodes a lot of specifics about how the game works and will continue to change as the game evolves. The `Input` struct, is likely to be used in many places because almost any part of the game may have cause to respond to input.

#### 3: `src/`
Packages in `src/<package>` are the gold standard of separation, however opportunities to move code into its own package without incurring costs my seldom appear. Modules in this tier may continue to be used for many games or other projects down the line.

Things that may make code a good canditate for this tier include:
- It doesn't depend on `game`.
- It provides broadly useful, or self-contained functionality which is not directly relevant to the game.
- It will not need to change in response to the game: A game designer or playtester make take issue with how this code is used, but would never call the code itself incorrect.
- It contains a lot of inner complexity about a specific topic which it abstracts away.
- It won't be used everywhere in the game, only in specific parts that deal with the package's specfic domain.

Data flow will generally go from the higher tiers of separation to the lower ones and rarely the other way. Higher tiers of separation are more desireable, but of course this has to be measured against the potential cost to complexity, duplication, and ergonomics. It is worth careful consideration for how to get more separation without paying these costs, even if it means reorganizing other parts of the code outside of the task at hand.
