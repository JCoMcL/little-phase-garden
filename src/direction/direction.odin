package direction

Cardinals::enum{ N,E,S,W }
SemiCardinals::enum{ N, NE, E, SE, S, SW, W, NW }
vec :: [2]f32

cardinal_offset :: proc(d:Cardinals) -> (v:vec) {
	switch d {
		case .N: v= {0,-1}
		case .E: v= {1,0}
		case .S: v= {0,1}
		case .W: v= {-1,0}
	}
	return
}
semicardinal_offset :: proc(d:SemiCardinals) -> (v:vec) {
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
vector :: proc{cardinal_offset, semicardinal_offset}

//TODO inverse of offset
