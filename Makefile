TITLE = little-phase-garden
ODIN_SRC = $(wildcard *.odin)
BINDINGS = $(shell find bindings -name '*.odin')
ASSETS = $(shell find assets -name '*.glb') # embedded by #load
RAYLIB_SRC = $(shell find deps/raylib/src deps/raylib/CMakeLists.txt deps/raylib/cmake -type f 2>/dev/null)

default: AGENTS.md $(TITLE) index.html clean

$(TITLE): $(ODIN_SRC) $(BINDINGS) $(ASSETS) build/linux/lib/libraylib.a
	odin build . -out=$@

# --- Dependencies ---

get_deps_cmd = git submodule update --init --recursive --depth=1

.PHONY: get-deps
get-deps:
	$(get_deps_cmd)

# --- Raylib ---

deps/raylib/CMakeLists.txt:
	$(get_deps_cmd) deps/raylib/

build/linux/lib/libraylib.a: deps/raylib/CMakeLists.txt $(RAYLIB_SRC)
	cmake -S deps/raylib -B build/linux/cmake -DCMAKE_BUILD_TYPE=Release \
		-DPLATFORM=Desktop -DBUILD_SHARED_LIBS=OFF -DBUILD_EXAMPLES=OFF
	cmake --build build/linux/cmake -j
	mkdir -p $(@D)
	cp build/linux/cmake/raylib/libraylib.a $@

# --- Emscripten ---

export EM_CONFIG := $(CURDIR)/deps/emsdk/.emscripten
EMCC := deps/emsdk/upstream/emscripten/emcc

web: build/web/index.html

build/web/$(TITLE).wasm: $(ODIN_SRC) $(ASSETS)
	mkdir -p $(@D)
	odin build . -target:js_wasm32 -build-mode:obj -out:$@

index.html: build/web/$(TITLE).wasm Makefile web/main.c web/shell.html $(BINDINGS) build/web/lib/libraylib.a
	$(EMCC) web/main.c $< build/web/lib/libraylib.a -o $@ --shell-file web/shell.html \
		-sUSE_GLFW=3 -sALLOW_MEMORY_GROWTH -sASYNCIFY -sSINGLE_FILE

build/web/lib/libraylib.a: $(EM_CONFIG) deps/raylib/CMakeLists.txt $(RAYLIB_SRC)
	cmake -S deps/raylib -B build/web/cmake -DCMAKE_BUILD_TYPE=Release -DPLATFORM=Web -DBUILD_EXAMPLES=OFF \
		-DCMAKE_TOOLCHAIN_FILE=$(CURDIR)/deps/emsdk/upstream/emscripten/cmake/Modules/Platform/Emscripten.cmake
	cmake --build build/web/cmake -j
	mkdir -p $(@D)
	cp build/web/cmake/raylib/libraylib.a $@

deps/emsdk/emsdk:
	$(get_deps_cmd) deps/emsdk/

$(EM_CONFIG): deps/emsdk/emsdk
	$< install 7.0.5
	$< activate 7.0.5

# --- tests ---

enumerate-gamepads: tests/enumerate-gamepads.odin
	odin run -file $<

# --- etc ---

# Everything committed since origin/master, to be applied with `git apply HEAD.patch`
# Git LFS files and submodules are only included as pointers, not their contents.
.PHONY: HEAD.patch
HEAD.patch:
	git diff-tree -p --binary --merge-base origin/master HEAD > $@

AGENTS.md: CLANKERS.md
	ln -sfr $< $@

run: little-phase-garden
	./$<

run-web: index.html
	$(BROWSER) --private-window $<

clean:
	rm -f little-phase-garden index.html build/web/game.wasm

clean-deps:
	rm -rf build

clean-all: clean clean-deps

.PHONY: web run clean clean-deps clean-all
