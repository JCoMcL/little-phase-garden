package game

import rl "bindings/raylib"
import "core:fmt"
import "core:math"
import "base:runtime"

Camera :: struct {
	position:vec2,
	distance:f32,
	rotation:f32
}
cam:Camera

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
nasa:Character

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

// --- Main ---

inp:Input = {zoomout = 2.5}
player:=&iori

winner:bool

update :: proc(delta:f32) {
	gather_input(&inp, .KEYBOARD, delta)
	gather_input(&inp, .MOUSE, delta)
	gather_input(&inp, .GP0, delta)
	gather_input(&inp, .GP1, delta)
	gather_input(&inp, .GP2, delta)
	gather_input(&inp, .GP3, delta)
	defer cleanup_input(&inp, delta)
	// Update

	player.velocity = blend(player.velocity, rl.Vector2Rotate(inp.move, -cam.rotation) * 2, 9 * delta)

	move_character(player, delta)

	facing_vec := player.velocity + inp.move
	if len_sqr(facing_vec) > 0.1 {
		t_rot:= vec_angle(facing_vec)
		player.rotation = blend_radians(player.rotation, t_rot, 0.2)
	}

	if collides(character_circle(player^), character_circle(sakana)) do winner = true

	cam.position = player.pos

	cam.distance = 2 + squared(inp.zoomout)
	cam.rotation += inp.orbit

	// check interaction
	if inp.interact {
		fmt.println("interact")
		circle := Circle{
			player.pos + inp.move*player.radius,
			player.radius * 1.2
		}
		if player == &nasa {
			col := collide_tiles(circle, &world)
			if col.depth > 0 {
				c_pos := circle.pos + col.normal * -(col.depth + circle.radius)
				t := get_tile_ref(&world, c_pos)
				if t.type == .TUFT do t.type = .GROUND
				return
			}
		}
		others := [2]^Character{&iori, &nasa}
		for c in others {
			if player == c do continue
			if collides(circle, character_circle(c^)) {
				player = c
				return
			}
		}

	}

}

draw :: proc() {
	rl.BeginDrawing()
	rl.ClearBackground(rl.GRAY)
	rl.BeginMode3D(rl_camera(cam))

	draw_tiles(&world)
	draw_character(iori)
	draw_character(sakana)
	draw_character(nasa)
	draw_objects()


	rl.EndMode3D()
	if winner do rl.DrawText("Your'e Winner", 20, 20, 80, rl.WHITE)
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

	// TODO default radius
	iori.radius = 0.2
	nasa.radius = 0.2
	sakana.radius = 0.2

	iori.pos = {4,4}

	sakana.pos = {6,11}

	load_character_model(&iori, "assets/girls/Iori.glb")
	load_character_model(&nasa, "assets/girls/Nasa.glb")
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
