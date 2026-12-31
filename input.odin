package game

import rl "bindings/raylib"
import "core:math"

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
	interact:bool,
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

gather_input ::proc(inp:^Input, dev:InputDevice, delta:f32) {
	gp:=gamepad_index(dev)

	// Move
	if dev == .KEYBOARD {
		inp.move.x += get_axis(rl.IsKeyDown(.A), rl.IsKeyDown(.D))
		inp.move.y += get_axis(rl.IsKeyDown(.W), rl.IsKeyDown(.S))
	}
	else if gp != -1 {
		inp.move.x += rl.GetGamepadAxisMovement(gp, .LEFT_X)
		inp.move.y += rl.GetGamepadAxisMovement(gp, .LEFT_Y)
	}

	inp.move = clamp_normal(inp.move)

	// Interact
	if dev == .KEYBOARD {
		inp.interact |= rl.IsKeyPressed(.SPACE)
	}
	else if gp != -1 {
		inp.interact |= rl.IsGamepadButtonPressed(gp, .RIGHT_FACE_DOWN)
	}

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
	inp.interact = false
}
