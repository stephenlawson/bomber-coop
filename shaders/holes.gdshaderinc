// Bullet holes through the fuselage's skin. holes.gd keeps the list. A coarse
// grid along and up each side says which holes are near, so skin without holes
// costs one look-up.
global uniform sampler2D hole_cells : repeat_disable, filter_nearest;   // up to four holes in each cell, counting from 1
global uniform sampler2D hole_list : repeat_disable, filter_nearest;    // upper row: place, radius. Lower row: way out, seed
global uniform vec4 hole_grid;      // where the grid begins along and up, cells per meter, how many holes there are

// How far from the nearest hole: below 1 is in it. The second number is its seed.
vec2 hole_at(vec3 at) {
	if (hole_grid.w < 0.5) {
		return vec2(100.0, 0.0);
	}
	ivec2 many = textureSize(hole_cells, 0);
	ivec2 cell = ivec2(floor((at.zy - hole_grid.xy) * hole_grid.z));
	if (cell.x < 0 || cell.y < 0 || cell.x >= many.x || cell.y * 2 >= many.y) {
		return vec2(100.0, 0.0);
	}
	cell.y += at.x > 0.0 ? many.y / 2 : 0;
	vec4 near = texelFetch(hole_cells, cell, 0) * 255.0;
	vec2 best = vec2(100.0, 0.0);
	for (int i = 0; i < 4; i++) {
		int which = int(near[i] + 0.5) - 1;
		if (which < 0) {
			break;
		}
		vec4 hole = texelFetch(hole_list, ivec2(which, 0), 0);
		vec4 way = texelFetch(hole_list, ivec2(which, 1), 0);
		vec3 off = at - hole.xyz;
		float deep = dot(off, way.xyz);
		if (abs(deep) > 0.12) {
			continue;
		}
		off -= way.xyz * deep;
		float turn = atan(dot(off, normalize(cross(way.xyz, vec3(0.0, 0.0, 1.0)))), off.z);
		float edge = 1.0 + 0.15 * sin(turn * 5.0 + way.w * 40.0) + 0.10 * sin(turn * 9.0 + way.w * 90.0) + 0.05 * sin(turn * 17.0 + way.w * 7.0);
		float far = length(off) / (hole.w * edge);
		if (far < best.x) {
			best = vec2(far, way.w);
		}
	}
	return best;
}

// Sunlight through the holes is drawn by holes.gd: they are too small for the
// shadow map, which would make them flicker.
bool for_shadows(mat4 projection) {
	return projection[3][3] > 0.5;
}
