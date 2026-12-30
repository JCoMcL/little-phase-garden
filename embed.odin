package game

import rl "bindings/raylib"
import "base:runtime"
import "core:c"

// Raylib has no LoadModelFromMemory, but it reads models through a callback which
// we can replace. Models have to be self-contained .glb files.

// The path is relative to this file, and is read when compiling
load_model :: proc($path:string, loc := #caller_location) -> rl.Model {
	return load_model_from_memory(embed_glb(path), loc)
}

load_animations :: proc($path:string, loc := #caller_location) -> []rl.ModelAnimation {
	return load_animations_from_memory(embed_glb(path), loc)
}

embed_glb :: proc($path:string) -> []u8 {
	#assert(#load(path, string)[:4] == "glTF", "not a .glb (if it's from Git LFS, run `git lfs pull`)")
	return #load(path)
}

load_model_from_memory :: proc(glb:[]u8, loc := #caller_location) -> rl.Model {
	begin_memory_load(glb, loc)
	defer end_memory_load()
	model := rl.LoadModel(MEMORY_FILE)
	assert(model.meshCount > 0, "couldn't load model", loc)
	return model
}

load_animations_from_memory :: proc(glb:[]u8, loc := #caller_location) -> []rl.ModelAnimation {
	begin_memory_load(glb, loc)
	defer end_memory_load()
	count:c.int
	anims := rl.LoadModelAnimations(MEMORY_FILE, &count)
	return anims[:count]
}

// The name is made up, but raylib needs the extension to pick a loader
@(private="file") MEMORY_FILE :: cstring("memory.glb")
@(private="file") memory_file:[]u8
@(private="file") load_location:runtime.Source_Code_Location

@(private="file")
begin_memory_load :: proc(data:[]u8, loc:runtime.Source_Code_Location) {
	memory_file = data
	load_location = loc
	rl.SetLoadFileDataCallback(read_memory_file)
}

@(private="file")
end_memory_load :: proc() {
	rl.SetLoadFileDataCallback(nil) // back to reading from disk
	memory_file = nil
}

@(private="file")
read_memory_file :: proc "c" (name:cstring, size:^c.int) -> [^]u8 {
	size^ = 0
	// Has to stop here, because raylib segfaults if it can't get a model's .bin
	if name != MEMORY_FILE {
		runtime.panic_contextless("model references another file, export it as a self-contained .glb", load_location)
	}
	out := ([^]u8)(rl.MemAlloc(c.uint(len(memory_file)))) // raylib frees this, so it has to be a copy
	if out == nil do return nil
	runtime.mem_copy_non_overlapping(out, raw_data(memory_file), len(memory_file))
	size^ = c.int(len(memory_file))
	return out
}
