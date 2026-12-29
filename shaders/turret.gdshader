shader_type spatial;
// Bare aluminium for the gun turrets: domes with two open slots, and the
// riveted rings where domes and windows meet the body.
render_mode cull_disabled;

uniform vec3 metal : source_color = vec3(0.77, 0.78, 0.79);
uniform float shine : hint_range(0.0, 1.0) = 0.88;
uniform float roughness_mid : hint_range(0.0, 1.0) = 0.33;
uniform sampler2D grime : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

// A ring: UV is meters along it, and meters in from its outer edge.
uniform bool ring = false;
uniform float bolts_at = 0.036;

// A dome, seen from the point its guns turn around, with the guns along -Z.
uniform float upside = 1.0;       // -1 for a dome that hangs below the plane
uniform float base = -0.12;       // height of its lower edge
uniform float wide = 0.62;
uniform float slot_at = 0.12;     // from the middle to each slot
uniform float slot_wide = 0.05;   // half the opening
uniform float slot_from = 0.0;    // how far the guns dip and rise, in radians
uniform float slot_to = 1.45;
uniform bool round_ends = false;  // the tail housing, which has no lower edge

varying vec3 at;

void vertex() {
	at = VERTEX;
}

// Distance to the edge of the nearest slot. Negative is inside it.
float slot(vec3 p) {
	float far = length(p.yz);
	float angle = atan(p.y, -p.z);
	float past = angle - clamp(angle, slot_from, slot_to);
	float along = abs(past) > 1.5 ? 1.0 : far * sin(past);
	return length(vec2(abs(p.x) - slot_at, along)) - slot_wide;
}

float line(float d, float half_wide, float px) {
	return 1.0 - smoothstep(half_wide, half_wide + px, abs(d));
}

// A row of round heads: along and across are meters from the row.
float heads(float along, float across, float apart, float radius, float px) {
	float d = length(vec2(mod(along, apart) - apart * 0.5, across));
	return 1.0 - smoothstep(radius - px * 0.5, radius + px, d);
}

void fragment() {
	vec3 p = vec3(at.x, at.y * upside, at.z);
	float open = 1.0;
	float seams = 0.0;
	float bolts = 0.0;
	float plate = 0.0;
	float soot = 0.0;
	float px = max(length(fwidth(at)) * 0.7, 0.0002);
	if (ring) {
		bolts = heads(UV.x, UV.y - bolts_at, 0.060, 0.0052, px);
	} else {
		open = slot(p);
		if (open < 0.0) {
			discard;
		}
		float high = p.y - base;
		float round_ = atan(p.x, -p.z) * length(p.xz);
		float over = atan(p.z, p.y - base + 0.35) * length(vec2(p.z, p.y - base + 0.35));
		// A thicker plate around each slot.
		float rim = slot_wide * 0.62;
		plate = 1.0 - smoothstep(rim, rim + px, open);
		seams = line(open - rim, 0.0012, px);
		bolts = heads(over, open - rim * 0.55, 0.042, 0.0036, px);
		if (!round_ends) {
			// The middle sheet, held to the side sheets by two rows of rivets.
			float sheet = abs(p.x) - (slot_at + slot_wide * 2.35);
			float above = step(0.062, high);
			seams = max(seams, line(sheet, 0.0013, px) * above);
			bolts = max(bolts, heads(over, abs(sheet) - 0.014, 0.045, 0.0034, px) * above);
			// The band at the bottom, with the fasteners that let the dome come off.
			float clear_ = step(rim, open);
			seams = max(seams, line(high - 0.060, 0.0014, px) * clear_);
			float turn = atan(p.x, -p.z) * wide;
			float screws = heads(turn, high - 0.030, wide * TAU / 32.0, 0.0085, px) * clear_;
			float cut = line(mod(turn, wide * TAU / 32.0) - wide * TAU / 64.0, 0.0012, px);
			bolts = max(bolts, screws * (1.0 - cut * 0.8));
			// One joint across the back.
			seams = max(seams, line(p.z - wide * 0.30, 0.0013, px) * above * clear_);
		}
		soot = exp(-open * 16.0) * smoothstep(0.30, 0.80, texture(grime, vec2(p.x * 5.0, atan(p.y, -p.z) * 0.35)).r);
	}
	float broad = texture(grime, at.xz * 0.55 + at.y * 0.3).r;
	float fine = texture(grime, at.zx * 4.0 + at.y * 2.0).r;
	float fade = 1.0 - smoothstep(0.004, 0.012, px);
	seams *= fade;
	bolts *= fade;

	vec3 color = metal * mix(0.93, 1.05, broad);
	color *= 1.0 - 0.62 * seams;
	color *= 1.0 - 0.22 * bolts;
	color *= mix(vec3(1.0), vec3(0.30, 0.28, 0.26), soot * 0.45);
	ALBEDO = color;
	METALLIC = shine * (1.0 - 0.6 * soot);
	ROUGHNESS = clamp(roughness_mid + (fine - 0.5) * 0.08 + (broad - 0.5) * 0.08 + soot * 0.3 + bolts * 0.10, 0.12, 0.95);
	if (FRONT_FACING) {
		// Lift the rivets and sink the seams.
		float height = 0.0011 * bolts - 0.0010 * seams + 0.0012 * plate;
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL);
		vec3 r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		vec3 bump = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
		NORMAL = normalize(abs(det) * NORMAL - bump * fade);
	} else {
		ALBEDO = vec3(0.045, 0.050, 0.035);      // the primed inside, in the dark
		METALLIC = 0.0;
		ROUGHNESS = 0.9;
		SPECULAR = 0.1;
	}
}
