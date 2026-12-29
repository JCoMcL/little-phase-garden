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
cam:Camera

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

TileType :: enum {
	VOID, // zero value, so it's also what's off the grid
	GROUND,
	TUFT,
}

Tile :: struct {
	type:TileType,
}

is_solid :: proc(grid:^TileGrid, pos:vec2) -> bool {
	switch get_tile(grid^, pos).type {
		case .VOID, .TUFT: return true
		case .GROUND: return false
	}
	return true
}

GRID_SIZE :: 32

TileGrid::[GRID_SIZE][GRID_SIZE]Tile

world:TileGrid

create_circle ::proc(grid:^TileGrid, radius:int, center_x:int, center_y:int) {
	for tx:=0; tx<len(grid); tx+=1 {
		col:=&grid[tx]
		for ty:=0; ty<len(col); ty+=1 {
			tile:=&col[ty]
			if squared(ty - center_y) + squared(tx - center_x) <= squared(radius) do tile.type = .GROUND
		}
	}
}



create_rectangle ::proc(grid:^TileGrid, x:int, y:int, w:int, h:int) {
	for tx:=0; tx<len(grid); tx+=1 {
		col:=&grid[tx]
		for ty:=0; ty<len(col); ty+=1 {
			tile:=&col[ty]
			if tx >= x && tx < x + w && ty >= y && ty < y + h do tile.type = .GROUND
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
	if tile.type == .VOID do return
	pos := to_vec3({f32(x), f32(y)})
	rl.DrawPlane(pos, {1,1}, {0x52, 0x38, 0x29, 0xff})
	if tile.type == .TUFT do rl.DrawModel(tuft, pos, 1, rl.WHITE)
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

// --- World objects ---

MAX_WORLD_OBJECTS :: 256

WorldObject :: struct {
	pos:vec2,
	model:rl.Model,
	radius:f32,
}
world_objects:[dynamic; MAX_WORLD_OBJECTS]WorldObject

collide_object :: proc(c:Circle, obj:WorldObject) -> Contact {
	return collide(c, Circle{obj.pos, obj.radius})
}

collide_world :: proc(c:Circle) -> (out:Contact) {
	out = collide_tiles(c, &world)
	for obj in world_objects do out = deepest(out, collide_object(c, obj))
	return
}

draw_objects :: proc() {
	for obj in world_objects do rl.DrawModel(obj.model, to_vec3(obj.pos), 1, rl.WHITE)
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

load_character_model :: proc(c:^Character, $path:string, loc := #caller_location) {
	c.model = load_model(path, loc)
	//assert(rl.IsModelValid(model))
	c.bounds = rl.GetModelBoundingBox(c.model)
}

character_circle :: proc(c:Character) -> Circle {
	return {c.pos, c.radius}
}

move_character :: proc(c:^Character, delta:f32) {
	c.pos, c.velocity = move_and_slide(character_circle(c^), c.velocity, delta, collide_world)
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

// not per-axis, because that fights against sliding along curves
blend_vec2 :: proc(a:vec2, b:vec2, amount:f32) -> vec2 {
	return rl.Vector2MoveTowards(a, b, amount)
}
blend :: proc{blend_f32, blend_vec2}

len_sqr::proc(v:vec2) -> f32 {
	return v.x * v.x + v.y * v.y
}

blend_radians :: proc(a:f32, b:f32, amount:f32) -> f32 {
	d := rl.Wrap(b - a, -math.PI, math.PI)
	return blend(a, a + d, amount)
}

// --- Input ---

get_axis :: proc(negative:bool, positive:bool) -> (out:f32) {
	if negative do out -= 1.0
	if positive do out += 1.0
	return
}

clamp_normal :: proc(v:vec2) -> vec2 {
	if len_sqr(v) > 1 do return rl.Vector2Normalize(v)
	return v
}

Input::struct{
	move:vec2,
	// advanced controls
	zoomout:f32,
	orbit:f32,
}

InputDevice::enum {
	KEYBOARD,
	MOUSE,
	GP0,
	GP1,
	GP2,
	GP3,
}

gamepad_index :: proc(d: InputDevice) -> i32 {
	#partial switch d {
		case .GP0: return 0
		case .GP1: return 1
		case .GP2: return 2
		case .GP3: return 3
	}
	return -1
}

inp:Input = {zoomout = 2.5}
gather_input ::proc(inp:^Input, dev:InputDevice, delta:f32) {
	// Move
	if dev == .KEYBOARD {
		inp.move.x += get_axis(rl.IsKeyDown(.A), rl.IsKeyDown(.D))
		inp.move.y += get_axis(rl.IsKeyDown(.W), rl.IsKeyDown(.S))
	}

	i:=gamepad_index(dev)
	if i != -1 {
		inp.move.x += rl.GetGamepadAxisMovement(i, .LEFT_X)
		inp.move.y += rl.GetGamepadAxisMovement(i, .LEFT_Y)
	}

	inp.move = clamp_normal(inp.move)

	// Camera
	if dev == .MOUSE {
		if rl.IsMouseButtonDown(.LEFT) {
			inp.orbit = rl.GetMouseDelta().x * -0.002
		} else {
		}
		inp.zoomout -= rl.GetMouseWheelMove() * 0.2
		inp.zoomout = math.clamp(inp.zoomout, 0, 10)
	}
}

// reset the inputs which need to be reset each frame
cleanup_input :: proc(inp:^Input, delta:f32) {
	inp.move = 0
	inp.orbit *= math.pow_f32(0.01, delta)
}

// --- Main ---

update :: proc(delta:f32) {
	gather_input(&inp, .KEYBOARD, delta)
	gather_input(&inp, .MOUSE, delta)
	gather_input(&inp, .GP0, delta)
	gather_input(&inp, .GP1, delta)
	gather_input(&inp, .GP2, delta)
	gather_input(&inp, .GP3, delta)
	defer cleanup_input(&inp, delta)
	// Update

	iori.velocity = blend(iori.velocity, rl.Vector2Rotate(inp.move, -cam.rotation) * 2, 9 * delta)

	move_character(&iori, delta)

	if len_sqr(iori.velocity) > 0.1 * 0.1 {
		t_rot:= math.atan2(iori.velocity.x, iori.velocity.y)
		iori.rotation = blend_radians(iori.rotation, t_rot, 0.2)
	}

	cam.position = iori.pos

	cam.distance = 2 + squared(inp.zoomout)
	cam.rotation += inp.orbit
}

draw :: proc() {
	rl.BeginDrawing()
	rl.ClearBackground(rl.GRAY)
	rl.BeginMode3D(rl_camera(cam))

	draw_tiles(world)
	draw_character(iori)
	draw_character(sakana)
	draw_objects()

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
tuft:rl.Model
stone:rl.Model

main :: proc() {
	when WEB do context = web_context()
	rl.SetConfigFlags({
		.VSYNC_HINT,
		.WINDOW_RESIZABLE,
	})
	rl.InitWindow(800, 450, "Little Phase Garden")
	defer rl.CloseWindow()

	create_rectangle(&world, 0, 0, 8, 6)
	world[4][6].type = .TUFT
	create_rectangle(&world, 1, 7, 6, 7)
	iori.radius = 0.2
	iori.pos = {4,4}

	sakana.pos = {6,11}

	load_character_model(&iori, "assets/girls/Iori.glb")
	load_character_model(&sakana, "assets/sakana.glb")

	tuft = load_model("assets/tuft_1.glb")
	stone = load_model("assets/stone.glb")
	append(&world_objects, WorldObject{pos = {3,3}, model = stone, radius = 0.45})

	when WEB {
		emscripten_set_main_loop(proc "c" () { context = web_context(); loop() }, 0, 1)
	} else {
		for loop() {}
	}
}
