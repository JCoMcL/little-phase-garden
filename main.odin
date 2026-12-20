package main

import rl "bindings/raylib"
import "core:fmt"
import "core:math"
import "base:runtime"

model:rl.Model

angle:f32
v:f32

draw :: proc() {
	rl.BeginDrawing()
	rl.ClearBackground(rl.GRAY)
	cam_pos:rl.Vector3 = {math.sin(angle), 1, math.cos_f32(angle)}
	rl.BeginMode3D(rl.Camera3D{cam_pos, {0,0,0}, {0,1,0}, 90, .PERSPECTIVE})
	s:f32=0.5
	rl.DrawModel(model, {0,-0.5 * s,0}, s, rl.WHITE)
	rl.DrawCubeWires({0,0.0,0}, 1,1,1, rl.BLACK)
	rl.DrawPlane({0,0,0}, {1,1}, rl.GREEN)
	rl.EndMode3D()
	rl.EndDrawing()
}

update :: proc(delta:f32) {
	if rl.IsMouseButtonDown(.LEFT) {
		v = -rl.GetMouseDelta().x / f32(rl.GetScreenWidth()) * 2
	} else {
		angle += delta * 0.1
	}
	angle += v
	v *= 0.99 //oof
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
	rl.InitWindow(800 if WEB else 32, 450 if WEB else 32, "window")
	defer rl.CloseWindow()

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
