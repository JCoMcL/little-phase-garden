package main

import rl "vendor:raylib"

draw :: proc() {
	rl.BeginDrawing()
	defer rl.EndDrawing()

	rl.ClearBackground(rl.WHITE)
}

update :: proc(delta:f32) {
}

loop :: proc() -> bool {
	update(rl.GetFrameTime())
	draw()
	return !rl.WindowShouldClose()
}

main :: proc() {
	rl.InitWindow(32,32, "window")
	for loop() {}
}
