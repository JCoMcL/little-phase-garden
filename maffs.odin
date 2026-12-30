package game

import "core:math"
import rl "bindings/raylib"

vec2 :: [2]f32

to_vec3 :: proc(v:vec2) -> [3]f32 {
	return {v.x, 0, v.y}
}

squared :: proc(i:$t) -> t { return i*i }

diff :: proc(a:$t,b:t) -> t{
	return abs(a-b)
}
blend_f32 :: proc(a:f32, b:f32, amount:f32) -> f32 {
	if amount >= diff(a,b) do return b
	return a + amount * math.sign(b-a)
}

blend_vec2 :: proc(a:vec2, b:vec2, amount:f32) -> vec2 {
	// rl's implementation is better than my per-axis one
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
vec_angle :: proc(v:vec2) -> f32 {
	return math.atan2(v.x, v.y)
}
