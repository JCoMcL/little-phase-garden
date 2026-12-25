ODIN_SRC := $(wildcard *.odin)
BINDINGS := $(shell find bindings -name '*.odin')
RAYLIB_SRC := $(shell find deps/raylib/src deps/raylib/CMakeLists.txt deps/raylib/cmake -type f 2>/dev/null)

# Desktop (the default target)

little-phase-garden: $(ODIN_SRC) $(BINDINGS) build/linux/lib/libraylib.a
	odin build . -out=$@

# --- Raylib ---

deps/raylib/CMakeLists.txt:
	git submodule update --init --recursive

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

build/web/index.html: Makefile web/main.c web/shell.html $(ODIN_SRC) $(BINDINGS) build/web/lib/libraylib.a
	odin build . -target:js_wasm32 -build-mode:obj -out:build/web/game
	$(EMCC) web/main.c build/web/game.wasm build/web/lib/libraylib.a -o $@ --shell-file web/shell.html \
		-sUSE_GLFW=3 -sALLOW_MEMORY_GROWTH -sASYNCIFY -sSINGLE_FILE

build/web/lib/libraylib.a: $(EM_CONFIG) deps/raylib/CMakeLists.txt $(RAYLIB_SRC)
	cmake -S deps/raylib -B build/web/cmake -DCMAKE_BUILD_TYPE=Release -DPLATFORM=Web -DBUILD_EXAMPLES=OFF \
		-DCMAKE_TOOLCHAIN_FILE=$(CURDIR)/deps/emsdk/upstream/emscripten/cmake/Modules/Platform/Emscripten.cmake
	cmake --build build/web/cmake -j
	mkdir -p $(@D)
	cp build/web/cmake/raylib/libraylib.a $@

deps/emsdk/emsdk:
	git submodule update --init deps/emsdk

$(EM_CONFIG): deps/emsdk/emsdk
	$< install 7.0.5
	$< activate 7.0.5

# --- etc ---

run: little-phase-garden
	./$<

run-web: build/web/index.html
	$(BROWSER) --private-window $<

clean:
	rm -f little-phase-garden build/web/index.html build/web/game.wasm

clean-deps:
	rm -rf build

clean-all: clean clean-deps

.PHONY: web run clean clean-deps clean-all
