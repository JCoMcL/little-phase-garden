little-phase-backyard: main.odin
	odin build -out=$@ -file $<

deps/raylib/build/raylib/libraylib.a: deps/raylib
	cmake -S $< -B $</build -DCMAKE_BUILD_TYPE=Release
	cmake --build $</build -j

libs/raylib: deps/raylib/build/raylib/libraylib.a
	cp -r "$$(odin root)/vendor/raylib" -T $@

run: little-phase-backyard
	./$<

clean:
	rm -f little-phase-backyard

clean-deps:
	rm -rf deps/raylib/build clean

clean-all: clean clean-deps

 .PHONY: run clean clean-deps clean-all

