package main

import rl "bindings/raylib"
import "core:fmt"
import "core:math"
import "base:runtime"

vec2 :: [2]f32

Camera :: struct {
	position:vec2,
	distance:f32,
	rotation:f32
}
cam:Camera = {{0,0}, 7, 0}

to_vec3 :: proc(v:vec2) -> [3]f32 {
	return {v.x, 0, v.y}
}
rl_camera :: proc(c:Camera) -> (out:rl.Camera) {
	out.target = {c.position.x, 0, c.position.y}
	out.position = to_vec3(c.position) + {
		math.sin_f32(c.rotation),
		1.3,
		math.cos_f32(c.rotation)
	} * c.distance
	out.up = {0,1,0}
	out.fovy = 30
	out.projection = .PERSPECTIVE

	return
}


// --- World ---

Tile :: struct {
	valid:bool
}

GRID_SIZE :: 32

TileGrid::[GRID_SIZE][GRID_SIZE]Tile

world:TileGrid

create_circle ::proc(grid:^TileGrid, radius:int, center_x:int, center_y:int) {
	for tx:=0; tx<len(grid); tx+=1 {
		col:=&grid[tx]
		for ty:=0; ty<len(col); ty+=1 {
			tile:=&col[ty]
			tile.valid |= squared(ty - center_y) + squared(tx - center_x) <= squared(radius)
		}
	}
}



create_rectangle ::proc(grid:^TileGrid, x:int, y:int, w:int, h:int) {
	for tx:=0; tx<len(grid); tx+=1 {
		col:=&grid[tx]
		for ty:=0; ty<len(col); ty+=1 {
			tile:=&col[ty]
			tile.valid |= tx >= x && tx < x + w && ty >= y && ty < y + h
		}
	}
}

// I should make some kind of macro out of this:
//	for tx:=0; tx<len(grid); tx+=1 {
//		col:=grid[tx]
//		for ty:=0; ty<len(col); ty+=1 {
//			tile:=col[ty]
//
//		}
//	}


draw_tile :: proc(x:int, y:int, tile:Tile) {
	if tile.valid {
		rl.DrawPlane({f32(x), 0, f32(y)}, {1,1}, rl.GREEN)
	}
}

draw_tiles :: proc(grid:TileGrid) {
	for tx:=0; tx<len(grid); tx+=1 {
		col:=grid[tx]
		for ty:=0; ty<len(col); ty+=1 {
			tile:=col[ty]
			draw_tile(tx, ty, tile)
		}
	}
}

get_tile :: proc(grid:TileGrid, pos:vec2) -> Tile {
	tx := int(math.floor(pos.x + 0.5))
	ty := int(math.floor(pos.y + 0.5))
	if tx < 0 || tx >= len(grid) || ty < 0 || ty >= len(grid[0]) do return {}
	return grid[tx][ty]
}

// --- Character ---

Character :: struct {
	velocity:vec2,
	pos:vec2,
	rotation:f32,
	radius:f32,
	model:rl.Model,
	bounds:rl.BoundingBox,
}
iori:Character

load_character_model :: proc(c:^Character, model_path:cstring) {
	assert(rl.FileExists(model_path))
	c.model = rl.LoadModel(model_path)
	//assert(rl.IsModelValid(model))
	c.bounds = rl.GetModelBoundingBox(c.model)
}

draw_character::proc(c:Character) {
	s:f32=0.5
	rl.DrawModelEx(c.model, {c.pos.x, - c.bounds.min.y * s, c.pos.y}, {0,1,0}, c.rotation * math.DEG_PER_RAD + 90, s, rl.WHITE)
	//rl.DrawModelEx(c.model, {c.pos.x, 0.1, c.pos.y}, {0,1,0}, c.rotation * math.DEG_PER_RAD + 90, {s,0,s} , rl.BLACK)
}


// --- Maffs ---

squared :: proc(i:$t) -> t { return i*i }

diff :: proc(a:$t,b:t) -> t{
	return abs(a-b)
}
blend_f32 :: proc(a:f32, b:f32, amount:f32) -> f32 {
	if amount >= diff(a,b) do return b
	return a + amount * math.sign(b-a)
}

blend_vec2 :: proc(a:vec2, b:vec2, amount:f32) -> vec2 {
	return {
		blend(a.x, b.x, amount),
		blend(a.y, b.y, amount),
	}
}
blend :: proc{blend_f32, blend_vec2}

len_sqr::proc(v:vec2) -> f32 {
	return v.x * v.x + v.y * v.y
}

blend_radians :: proc(a:f32, b:f32, amount:f32) -> f32 {
	d := rl.Wrap(b - a, -math.PI, math.PI)
	return blend(a, a + d, amount)
}

// --- Main ---

Input::struct{
	move:vec2,
	// advanced controls
	zoom:f32,
	orbit:f32,
}
input:Input

v:f32
update :: proc(delta:f32) {
	inp:vec2
	if rl.IsKeyDown(.A) do inp.x -= 1
	if rl.IsKeyDown(.D) do inp.x += 1
	if rl.IsKeyDown(.W) do inp.y -= 1
	if rl.IsKeyDown(.S) do inp.y += 1

	f
	inp = rl.Vector2Rotate(inp, -cam.rotation)
	iori.velocity = blend(iori.velocity, rl.Vector2Normalize(inp) * 2, 9 * delta)

	prev_pos:=iori.pos
	iori.pos += iori.velocity * delta
	if !get_tile(world, iori.pos).valid do iori.pos = prev_pos

	if len_sqr(iori.velocity) > 0.1 * 0.1 {
		t_rot:= math.atan2(iori.velocity.x, iori.velocity.y)
		iori.rotation = blend_radians(iori.rotation, t_rot, 0.2)
	}

	cam.position = iori.pos

	if rl.IsMouseButtonDown(.LEFT) {
		v = rl.GetMouseDelta().x * -0.01
	}
	cam.distance -= rl.GetMouseWheelMove()
	cam.rotation += v
	v *= math.pow(f32(0.1), delta) //woof
}

draw :: proc() {
	rl.BeginDrawing()
	rl.ClearBackground(rl.GRAY)
	rl.BeginMode3D(rl_camera(cam))

	draw_tiles(world)
	draw_character(iori)
	draw_character(sakana)

	rl.EndMode3D()
	rl.EndDrawing()
}

loop :: proc() -> bool {
	update(rl.GetFrameTime())
	draw()
	return !rl.WindowShouldClose()
}

WEB :: ODIN_ARCH == .wasm32

when WEB {
	foreign import emscripten "env.o" // resolved by emcc
	@(default_calling_convention="c")
	foreign emscripten {
		emscripten_set_main_loop :: proc(callback: proc "c" (), fps: i32, simulate_infinite_loop: i32) ---
	}
}

sakana:Character

main :: proc() {
	rl.SetConfigFlags({
		.VSYNC_HINT,
		.WINDOW_RESIZABLE,
	})
	rl.InitWindow(800, 450, "Little Phase Garden")
	defer rl.CloseWindow()

	create_rectangle(&world, 0, 0, 8, 6)
	world[4][6].valid = true
	create_rectangle(&world, 1, 7, 6, 7)
	iori.radius = 0.1
	iori.pos = {4,4}

	sakana.pos = {6,11}

	load_character_model(&iori, "assets/girls/Iori.glb")
	load_character_model(&sakana, "assets/sakana.glb")

	when WEB {
		emscripten_set_main_loop(proc "c" () { context = runtime.default_context(); loop() }, 0, 1)
	} else {
		for loop() {}
	}
}
