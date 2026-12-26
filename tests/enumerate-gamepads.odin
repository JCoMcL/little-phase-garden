package test

import rl "../bindings/raylib"
import sdl "vendor:sdl2"
import "core:fmt"

MAX_GAMEPADS :: 16

main :: proc() {
	fmt.println("=== Raylib ===")
	rl.SetTraceLogLevel(.NONE)
	rl.InitWindow(1, 1, "enumerate gamepads")
	rl.SetWindowState({.WINDOW_HIDDEN})

	count: int
	for i in i32(0) ..< MAX_GAMEPADS {
		if !rl.IsGamepadAvailable(i) do continue
		fmt.printfln("GP%d: %s", i, rl.GetGamepadName(i))
		count += 1
	}
	if count == 0 do fmt.println("No gamepads detected")

	rl.CloseWindow()

	fmt.println()
	fmt.println("=== SDL2 ===")
	if err := sdl.Init({.GAMECONTROLLER, .JOYSTICK}); err != 0 {
		fmt.printfln("SDL_Init failed: %s", sdl.GetError())
		return
	}
	defer sdl.Quit()

	n := sdl.NumJoysticks()
	sdl_count: int
	for i in i32(0) ..< n {
		if !sdl.IsGameController(i) do continue
		name := sdl.GameControllerNameForIndex(i)
		if name == nil do name = "(unknown)"
		fmt.printfln("GP%d: %s", i, name)
		sdl_count += 1
	}
	if sdl_count == 0 do fmt.println("No gamepads detected")
}
