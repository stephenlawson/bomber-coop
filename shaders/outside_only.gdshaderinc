// Smoke, sparks and flashes are flat sheets, so one beside the plane would cut
// through the cabin. This says where the inside is. hull.gd fills in the shape.
global uniform sampler2D hull_skin : repeat_enable, filter_linear;   // across: once round the skin, down: nose to tail. How far out, how high the middle is
global uniform vec3 hull_rows;         // where the first row is, meters between rows, how many

bool in_the_cabin(vec3 at) {
	float row = (at.z - hull_rows.x) / max(hull_rows.y, 0.001);
	if (row < 0.0 || row > hull_rows.z - 1.0) {
		return false;
	}
	float down = (row + 0.5) / hull_rows.z;
	float middle = texture(hull_skin, vec2(0.5, down)).g;
	vec2 out_ = vec2(at.x, at.y - middle);
	float round_ = (atan(out_.x, out_.y) / TAU + 0.5) + 0.5 / float(textureSize(hull_skin, 0).x);
	return length(out_) < texture(hull_skin, vec2(round_, down)).r;
}
