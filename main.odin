package main

import rl "bindings/raylib"
import "core:fmt"
import "core:math"
import "base:runtime"

model:rl.Model

angle:f32

vec2 :: [2]f32

Character :: struct {
	velocity:vec2,
	pos:vec2,
	rotation:f32,
	radius:f32,
}
iori:Character

cam:rl.Camera = {{0,0,0}, {0,0,0}, {0,1,0}, 90, .PERSPECTIVE}

// --- World ---

Tile :: struct {
	valid:bool
}

TileGrid::[32][32]Tile

world:TileGrid

create_circle ::proc(grid:^TileGrid, radius:int, center_x:int, center_y:int) {
	for ty:=0; ty<len(grid); ty+=1 {
		col:=&grid[ty]
		for tx:=0; tx<len(col); tx+=1 {
			tile:=&col[tx]
			tile.valid |= squared(ty - center_y) + squared(tx - center_x) <= squared(radius)
		}
	}
}

// I should make some kind of macro out of this:
//	for ty:=0; ty<len(grid); ty+=1 {
//		col:=grid[ty]
//		for tx:=0; tx<len(col); tx+=1 {
//			tile:=col[tx]
//
//		}
//	}

tile_this_frame:int
draw_tile :: proc(x:int, y:int, tile:Tile) {
	if tile.valid {
		rl.DrawPlane({f32(x), 0, f32(y)}, {1,1}, rl.GREEN)
		tile_this_frame += 1
	}
}

draw_tiles :: proc(grid:TileGrid) {
	for ty:=0; ty<len(grid); ty+=1 {
		col:=grid[ty]
		for tx:=0; tx<len(col); tx+=1 {
			tile:=col[tx]
			draw_tile(tx-16, ty-16, tile)
		}
	}
}

// --- Draw ---

draw_character::proc(c:Character, m:rl.Model) {
	s:f32=0.5
	rl.DrawModelEx(m, {c.pos.x, -0.5*s, c.pos.y}, {0,1,0}, c.rotation * math.DEG_PER_RAD + 90, s, rl.WHITE)}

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

// --- Loops ---

v:f32
update :: proc(delta:f32) {
	inp:vec2
	if rl.IsKeyDown(.A) do inp.x -= 1
	if rl.IsKeyDown(.D) do inp.x += 1
	if rl.IsKeyDown(.W) do inp.y -= 1
	if rl.IsKeyDown(.S) do inp.y += 1
	inp = rl.Vector2Rotate(inp, -angle)
	iori.velocity = blend(iori.velocity, inp, 3 * delta)

	iori.pos += iori.velocity * delta
	if len_sqr(iori.velocity) > 0.1 * 0.1 {
		t_rot:= math.atan2(iori.velocity.x, iori.velocity.y)
		iori.rotation = blend_radians(iori.rotation, t_rot, 0.2)
	}
	if iori.pos.x > 0.5-iori.radius do iori.pos.x = 0.5-iori.radius
	if iori.pos.x < -.5+iori.radius do iori.pos.x = -.5+iori.radius
	if iori.pos.y > 0.5-iori.radius do iori.pos.y = 0.5-iori.radius
	if iori.pos.y < -.5+iori.radius do iori.pos.y = -.5+iori.radius

	if rl.IsMouseButtonDown(.LEFT) {
		v = rl.GetMouseDelta().x * -0.01
	} else {
		angle += delta * 0.1
	}
	angle += v
	v *= 0.99 //woof
}

draw :: proc() {
	rl.BeginDrawing()
	rl.ClearBackground(rl.GRAY)
	cam.position = {math.sin(angle), 1, math.cos_f32(angle)}
	rl.BeginMode3D(cam)

	rl.DrawCubeWires({0,0.0,0}, 1,1,1, rl.BLACK)
	draw_tiles(world)
	draw_character(iori, model)
	fmt.println(tile_this_frame)
	tile_this_frame = 0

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

main :: proc() {
	rl.SetConfigFlags({
		.VSYNC_HINT,
		.WINDOW_RESIZABLE,
	})
	rl.InitWindow(800, 450, "Little Phase Garden")
	defer rl.CloseWindow()

	create_circle(&world, 5, 16, 16)
	iori.radius = 0.1

	when WEB {
		// The browser can't block in a loop; emscripten calls us once per frame.
		// There is no filesystem, so no model is loaded.
		emscripten_set_main_loop(proc "c" () { context = runtime.default_context(); loop() }, 0, 1)
	} else {
		assert(rl.FileExists("assets/girls/Iori.glb"))
		model = rl.LoadModel("assets/girls/Iori.glb")
		defer rl.UnloadModel(model)
		//assert(rl.IsModelValid(model))

		b := rl.GetModelBoundingBox(model)
		fmt.println(b.max.x - b.min.x, b.max.y - b.min.y, b.max.z - b.min.z)

		for loop() {}
	}
}
