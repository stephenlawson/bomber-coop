// Quilted cloth: diamonds held down by stitches, and a bound seam wherever two
// panels meet. p is in meters. Gives how the cloth leans along x and y, and how
// far down a stitch is pulled, from 0 to 1.

float quilt_height(vec2 p) {
	vec2 d = vec2(p.x + p.y * 1.25, p.x - p.y * 1.25) / 0.150;
	vec2 far = abs(fract(d) - 0.5) * 2.0;             // 1 on a stitch
	vec2 puff = 1.0 - pow(far, vec2(5.0));
	return puff.x * puff.y;
}

vec3 quilt(vec2 p, float px) {
	const float STEP = 0.0035;
	float h = quilt_height(p);
	vec2 lean = vec2(quilt_height(p + vec2(STEP, 0.0)) - h, quilt_height(p + vec2(0.0, STEP)) - h) * (0.0080 / STEP);
	float fade = 1.0 - smoothstep(0.006, 0.030, px);
	return vec3(lean * fade, (1.0 - h) * mix(0.45, 1.0, fade));
}

// A bound edge where off is the distance to the seam, with snaps along it.
// x: is it the tape, y: is it a snap, z: how the tape leans.
vec3 seam(float off, float along, float px) {
	float tape = 1.0 - smoothstep(0.015, 0.017 + px, abs(off));
	float snap = 1.0 - smoothstep(0.0055, 0.0075 + px, length(vec2(off, mod(along, 0.17) - 0.085)));
	return vec3(tape, snap * (1.0 - smoothstep(0.004, 0.012, px)), tape * clamp(off / 0.016, -1.0, 1.0) * 0.55);
}
