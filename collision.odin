package game

import "core:math"
import "core:math/linalg"
import "src/direction"

Circle :: struct {
	pos:vec2,
	radius:f32,
}

// How to get the first shape out of the second: first.pos += normal * depth
// To push the second shape away instead: second.pos -= normal * depth
// A depth of 0 means there is no collision.
Contact :: struct {
	normal:vec2,
	depth:f32,
}

collide :: proc(a:Circle, b:Circle) -> Contact {
	offset := a.pos - b.pos
	dist := linalg.length(offset)
	depth := a.radius + b.radius - dist
	if depth <= 0 do return {}
	if dist == 0 do return {{1,0}, depth} // concentric, so any direction will do
	return {offset / dist, depth}
}
collides :: proc(a:Circle, b:Circle) -> bool {
	return len_sqr(a.pos - b.pos) < squared(a.radius + b.radius)
}

deepest :: proc(a:Contact, b:Contact) -> Contact {
	return b if b.depth > a.depth else a
}

// Tile centers are on whole numbers. Anything off the grid is solid.
// Only checks the surrounding 3x3, so the radius can't be more than 1.
collide_tiles :: proc(c:Circle, grid:^TileGrid) -> (out:Contact) {
	tile_pos := linalg.floor(c.pos + 0.5) // the one containing the center
	if is_solid(grid, tile_pos) do return escape_tile(c, grid, tile_pos)

	x, y := int(tile_pos.x), int(tile_pos.y)
	for tile, dir in get_surrounding(grid, x, y) {
		if !is_solid(tile) do continue
		side := direction.vector(dir)
		closest := linalg.clamp(c.pos, tile_pos + side - 0.5, tile_pos + side + 0.5)
		hit := collide(c, Circle{closest, 0})
		if closest == c.pos do hit.normal = -linalg.normalize(side) // exactly on the edge
		out = deepest(out, hit)
	}
	return
}

// Inside of a solid tile, so leave by the nearest side which is open
escape_tile :: proc(c:Circle, grid:^TileGrid, tile:vec2) -> Contact {
	out := Contact{depth = math.INF_F32}
	for t, dir in get_adjacent(grid, int(tile.x), int(tile.y)) {
		if is_solid(t) do continue
		side := direction.vector(dir)
		depth := c.radius + 0.5 - linalg.dot(c.pos - tile, side)
		if depth < out.depth do out = {side, depth}
	}
	if out.depth == math.INF_F32 do return {depth = c.radius + 0.5} // completely enclosed
	return out
}

// remove the part of the velocity which points into the surface
slide :: proc(velocity:vec2, normal:vec2) -> vec2 {
	return velocity - normal * min(linalg.dot(velocity, normal), 0)
}

MAX_CONTACTS :: 8 // per step
TOLERANCE :: 0.0001 // overlaps smaller than this are ignored

// Moves a circle, deflecting off of whatever `query` says it collides with.
// If there's no way to fit, like in a gap that's too narrow, it stays where it was.
move_and_slide :: proc(circle:Circle, velocity:vec2, delta:f32, query:proc(Circle) -> Contact) -> (pos:vec2, vel:vec2) {
	c := circle
	vel = velocity

	// Small steps, otherwise fast movement could skip past what it should hit
	max_step := max(c.radius * 0.25, 0.01)
	steps := max(1, int(math.ceil(linalg.length(vel) * delta / max_step)))
	step_time := delta / f32(steps)
	for _ in 0..<steps {
		start := c.pos
		c.pos += vel * step_time

		hit := query(c)
		for i := 0; i < MAX_CONTACTS && hit.depth > TOLERANCE; i += 1 {
			c.pos += hit.normal * hit.depth
			vel = slide(vel, hit.normal)
			hit = query(c)
		}
		if hit.depth <= TOLERANCE do continue

		// Wedged: pushing out of one thing pushes into another. Only move if that doesn't make it worse.
		allowed := max(TOLERANCE * 2, query({start, c.radius}).depth)
		if hit.depth < allowed do continue
		c.pos = start + vel * step_time
		if query(c).depth > allowed {
			c.pos = start
			vel = 0
		}
	}
	return c.pos, vel
}
