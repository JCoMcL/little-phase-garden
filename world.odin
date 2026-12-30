package main

import rl "bindings/raylib"
import "core:math"

// --- Tiles ---

TileType :: enum {
	VOID,
	GROUND,
	TUFT,
}
TileArchetype :: struct {
	walkable:bool,
	color:rl.Color,
}
tile_archetypes := [TileType]TileArchetype {
	.VOID = {
		walkable = false
	},
	.GROUND = {
		walkable = true,
		color = {0x52, 0x38, 0x29, 0xff}
	},
	.TUFT = {
		walkable = false,
		color = {0x52, 0x38, 0x29, 0xff}
	}
}

Tile :: struct {
	type:TileType,
}

archetype :: proc(t:Tile) -> TileArchetype {
	return tile_archetypes[t.type]
}

is_tile_solid :: proc(t:Tile) -> bool {
	return !archetype(t).walkable
}
is_tile_at_pos_solid :: proc(grid:^TileGrid, pos:vec2) -> bool {
	grid:=grid
	return is_tile_solid(get_tile(grid^, pos))
}
is_solid :: proc{is_tile_solid, is_tile_at_pos_solid}

draw_tile :: proc(x:int, y:int, tile:Tile) {
	if tile.type == .VOID do return
	pos := to_vec3({f32(x), f32(y)})
	rl.DrawPlane(pos, {1,1}, archetype(tile).color)
	if tile.type == .TUFT do rl.DrawModel(tuft, pos, 1, rl.WHITE)
}

// --- Grid ---

TileGrid::[32][32]Tile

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

try_index :: proc(grid:TileGrid, x:int, y:int) -> Tile {
	if x < 0 || y < 0 || x >= len(grid) || x >= len(grid[x]) do return {}
	return grid[x][y]
}

get_tile :: proc(grid:TileGrid, pos:vec2) -> Tile {
	x := int(math.floor(pos.x + 0.5))
	y := int(math.floor(pos.y + 0.5))
	return try_index(grid, x, y)
}

Cardinals::enum{ N,E,S,W }

get_adjacent :: proc(grid:TileGrid, x:int, y:int) -> [Cardinals]Tile {
	return {
		.N = try_index(grid, x,y-1),
		.E = try_index(grid, x+1,y),
		.S = try_index(grid, x,y+1),
		.W = try_index(grid, x-1,y),
	}
}

SemiCardinals::enum{ N, NE, E, SE, S, SW, W, NW }

get_surrounding :: proc(grid:TileGrid, x:int, y:int) -> [SemiCardinals]Tile {
	adj := get_adjacent(grid,x,y)
	return {
		.N = adj[.N],
		.E = adj[.E],
		.S = adj[.S],
		.W = adj[.W],
		.NE = try_index(grid, x+1,y-1),
		.SE = try_index(grid, x+1,y+1),
		.SW = try_index(grid, x-1,y+1),
		.NW = try_index(grid, x-1,y-1),
	}
}

cardinal_offset :: proc(d:Cardinals) -> (v:vec2) {
	switch d {
		case .N: v= {0,-1}
		case .E: v= {1,0}
		case .S: v= {0,1}
		case .W: v= {-1,0}
	}
	return
}
semicardinal_offset :: proc(d:SemiCardinals) -> (v:vec2) {
	switch d {
		case .N: v= {0,-1}
		case .NE:v= {1,-1}
		case .E: v= {1,0}
		case .SE:v= {1,1}
		case .S: v= {0,1}
		case .SW:v= {-1,1}
		case .W: v= {-1,0}
		case .NW:v= {-1,-1}
	}
	return
}
offset :: proc{cardinal_offset, semicardinal_offset}

// --- Main ---

draw_tiles :: proc(grid:TileGrid) {
	for x:=0; x<len(grid); x+=1 {
		col:=grid[x]
		for y:=0; y<len(col); y+=1 {
			tile:=col[y]
			draw_tile(x, y, tile)
		}
	}
}

