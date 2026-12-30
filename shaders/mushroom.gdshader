shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// An atomic cloud. The sheet it is drawn on is moved in front of it, facing the eye, and
// for every pixel a ray goes through the shape behind: a rolling ring with a dome on
// top, the stem below it, and the skirt of dust along the ground. In meters from the
// ground below the burst, y up.

#include "res://shaders/air.gdshaderinc"

uniform sampler3D billows : repeat_enable, filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 haze : source_color = vec3(0.60, 0.68, 0.76);
uniform vec3 sun_dir = vec3(0.4, 0.5, 0.3);
uniform float age = 60.0;
uniform float size = 1.0;
uniform float burst = 580.0;
uniform float height = 9000.0;

varying vec3 place;          // of this pixel on the sheet
varying flat vec3 from_;
varying flat vec4 head;      // height of its middle, radius, the ring's thickness, how far it has rolled
varying flat vec3 stem;      // radius below, how high it reaches, radius of the skirt
varying flat float hot;
varying flat float ring;       // radius of the ring. The ball of fire has none yet

void vertex() {
	vec4 h;
	vec3 st;
	float grown = 1.0 - exp(-age / 95.0);
	float young = 1.0 - exp(-age * 2.4);
	float fast = 1.0 - exp(-age / 16.0);
	h.x = burst + 11200.0 * size * (1.0 - exp(-age / 190.0));
	h.y = size * (235.0 * young + 650.0 * fast + 2350.0 * grown);
	h.z = h.y * mix(1.0, 0.50, smoothstep(2.0, 22.0, age));
	h.w = 5.0 * log(1.0 + age / 9.0);
	st.x = size * (90.0 + 330.0 * (1.0 - exp(-age / 45.0)));
	st.y = h.x;
	st.z = size * 3300.0 * (1.0 - exp(-age / 42.0));
	hot = exp(-age / 3.2) + 0.030 * exp(-age / 24.0);

	vec3 e = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	// A ball around all of it.
	float top = h.x + h.y * 1.2;
	vec3 middle = vec3(0.0, top * 0.5, 0.0);
	float r = length(vec2(top * 0.5, max(max(h.y * 1.5, st.z * 1.45), 300.0)));
	vec3 to = middle - e;
	float far = length(to);
	float near = max(far - r, 70.0);
	vec3 way = to / far;
	float wide;
	if (far > r * 1.12) {
		wide = near * r / sqrt(far * far - r * r) * 1.05;
	} else {
		// In it or right beside it: the sheet fills the view, whichever way that goes.
		way = normalize((inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
		near = 70.0;
		wide = near * 6.0;
	}
	vec3 side = normalize(cross(way, abs(way.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 over = cross(side, way);
	head = h;
	stem = st;
	from_ = e;
	ring = h.y * 0.56 * smoothstep(3.0, 20.0, age);
	vec3 on_ = e + way * near + (side * VERTEX.x + over * VERTEX.y) * wide;
	place = on_;
	VERTEX = on_;
}

// Meters to the surface, less than zero inside. what: 0 the head, 1 the stem and the dust.
float shape(vec3 p, out float what) {
	float r = length(p.xz);
	float y = p.y - head.x;
	// The ring, and the dome it carries.
	vec2 q = vec2(r - ring, y * 1.10 + ring * 0.10);
	float top = length(q) - head.z * 0.86;
	float grown = clamp(ring / (head.y * 0.56), 0.0, 1.0);
	float dome = length(vec3(p.x, (y - head.y * 0.10 * grown) * mix(1.0, 1.35, grown), p.z)) - head.y * 0.80;
	dome = max(dome, -(y + head.y * mix(1.0, 0.18, grown)));
	float k = head.y * 0.30;
	float h = clamp(0.5 + 0.5 * (dome - top) / k, 0.0, 1.0);
	float d = mix(dome, top, h) - k * h * (1.0 - h);
	what = 0.0;
	// The stem widens towards the ground and where it feeds the head. It is drawn up a while after the flash.
	float rises = smoothstep(4.0, 11.0, age);
	if (rises > 0.0) {
		float up = clamp(p.y / max(stem.y, 1.0), 0.0, 1.0);
		float wide = stem.x * (0.85 + 1.5 * exp(-p.y / (420.0 * size)) + 1.5 * pow(up, 7.0));
		float reach = burst + (head.x - burst) * mix(0.25, 1.0, smoothstep(6.0, 40.0, age));
		float s = max(r - wide * rises, p.y - reach);
		// The skirt of dust, thickest at its ragged rim.
		float rim = stem.z * (0.62 + 0.75 * textureLod(noise, p.xz / (11000.0 * size) + 0.2, 0.0).r);
		float thick = size * (70.0 + 190.0 * (1.0 - exp(-age / 50.0))) * (0.55 + 0.45 * smoothstep(0.35, 0.95, r / max(rim, 1.0)));
		float g = max(p.y - thick, r - rim);
		if (r < rim) {
			g = p.y - thick;
		}
		s = min(s, g);
		float m = head.y * 0.16;
		float e = clamp(0.5 + 0.5 * (s - d) / m, 0.0, 1.0);
		what = 1.0 - e;
		d = mix(s, d, e) - m * e * (1.0 - e);
	}
	return d;
}

// How much of it belongs to the dust along the ground.
float skirt(vec3 p, float what) {
	return what * (1.0 - smoothstep(200.0 * size, 520.0 * size, p.y)) * smoothstep(stem.x * 1.2, stem.x * 2.6, length(p.xz));
}

float two_sizes(vec3 q) {
	return textureLod(billows, q, 0.0).r * 0.64 + textureLod(billows, q * 2.7 + 0.31, 0.0).r * 0.36;
}

// The lumps, carried round by the rolling of the ring. So that they are not drawn out into
// hair, they are only turned a little and then faded into fresh ones.
float lumps(vec3 p, float what, float fine) {
	float r = length(p.xz);
	float n;
	vec3 q;
	if (what < 0.5) {
		float unit = head.y * 2.1;
		vec2 around = vec2(r - ring, p.y - head.x);
		vec2 out_ = p.xz / max(r, 1.0);
		float much = 1.3 * exp(-pow(length(around) / max(head.z * 1.5, 1.0), 2.0)) * smoothstep(0.0, head.y * 0.5, r);
		float one = fract(head.w * 0.5);
		float two = fract(head.w * 0.5 + 0.5);
		float a = (one - 0.5) * much;
		vec2 t = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * around;
		q = vec3(out_.x * (t.x + ring), t.y, out_.y * (t.x + ring)) / unit;
		n = two_sizes(q);
		float other = abs(one * 2.0 - 1.0);
		if (other > 0.02) {
			a = (two - 0.5) * much;
			t = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * around;
			n = mix(n, two_sizes(vec3(out_.x * (t.x + ring), t.y, out_.y * (t.x + ring)) / unit + 0.43), other);
		}
	} else {
		float unit = 900.0 * size + stem.x * 2.2;
		q = vec3(p.x, p.y - (head.x - burst) * 0.75, p.z) / unit;
		n = mix(two_sizes(q), two_sizes(p / (3400.0 * size) + 0.6), skirt(p, what));
	}
	if (fine > 0.0) {
		n = mix(n, n * 0.82 + textureLod(billows, q * 7.3 + 0.17, 0.0).r * 0.18, fine);
	}
	return n;
}

// Meters inside the lumpy surface, or less than zero. n: the lumps, less in the hollows.
float dense(vec3 p, float fine, out float what, out float n) {
	float d = shape(p, what);
	float low = skirt(p, what);
	float bump = mix(mix(head.y * 0.44 * smoothstep(0.5, 11.0, age + 0.8), stem.x * 1.0 + 60.0 * size, what), 260.0 * size, low);
	n = 0.5;
	if (d > bump) {
		return -d;
	}
	n = lumps(p, what, fine);
	return (n - 0.47) * bump * 2.0 - d;
}

void fragment() {
	vec3 ray = normalize(place - from_);
	// Only between the ground and the top, and near the axis.
	float top = head.x + head.y * 1.25;
	float t0 = 0.0;
	float t1 = 1e6;
	float a = (0.0 - from_.y) / ray.y;
	float b = (top - from_.y) / ray.y;
	if (abs(ray.y) > 1e-4) {
		t0 = max(t0, min(a, b));
		t1 = min(t1, max(a, b));
	} else if (from_.y > top || from_.y < 0.0) {
		discard;
	}
	float reach = max(head.y * 1.5, stem.z * 1.4);
	float qa = dot(ray.xz, ray.xz);
	float qb = dot(from_.xz, ray.xz);
	float qc = dot(from_.xz, from_.xz) - reach * reach;
	float root = qb * qb - qa * qc;
	if (root < 0.0) {
		discard;
	}
	root = sqrt(root);
	t0 = max(t0, (-qb - root) / max(qa, 1e-6));
	t1 = min(t1, (-qb + root) / max(qa, 1e-6));
	if (t1 <= t0) {
		discard;
	}
	float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 sun = normalize(sun_dir);
	float least = max(head.y * 0.045, 9.0);
	float t = t0 + dither * least;
	float left = 1.0;                      // light that still comes through
	vec3 light = vec3(0.0);
	float first = -1.0;
	float pixel = length(fwidth(ray));
	for (int i = 0; i < 90 && t < t1 && left > 0.02; i++) {
		vec3 p = from_ + ray * t;
		float what;
		float n;
		float fine = 1.0 - smoothstep(0.02, 0.09, pixel * t / head.y);
		float in_ = dense(p, fine, what, n);
		if (in_ <= 0.0) {
			t += max(-in_ * 0.72, least);
			continue;
		}
		if (first < 0.0) {
			first = t;
		}
		float step_ = least * mix(1.0, 1.8, 1.0 - left);
		float soft = mix(head.y * 0.055, stem.x * 0.22 + 14.0, what);
		float thin = mix(1.0, 0.75, what) * (1.0 - smoothstep(700.0, 1500.0, age));
		// The skirt thins out as the dust settles.
		float low = skirt(p, what);
		thin *= mix(1.0, mix(0.55, 0.20, smoothstep(60.0, 420.0, age)) * smoothstep(0.40, 0.62, n), low);
		float d = clamp(in_ / soft, 0.0, 1.0) * thin;
		float gone = 1.0 - exp(-d * step_ / soft * 1.5);
		// Sunlight that gets here, looked up in two places on the way to the sun.
		float w2;
		float n2;
		float reach_ = mix(head.y, stem.x * 1.6, what);
		float shade = max(dense(p + sun * reach_ * 0.12, 0.0, w2, n2), 0.0) + max(dense(p + sun * reach_ * 0.40, 0.0, w2, n2), 0.0) * 0.5;
		float sunny = exp(-shade / (reach_ * 0.085)) * (0.55 + 0.45 * exp(-in_ / soft * 0.35));
		float hollow = smoothstep(0.36, 0.68, n);
		sunny *= mix(0.62, 1.0, hollow);
		float sky = (0.22 + 0.34 * clamp((p.y - head.x) / head.y + 0.5, 0.0, 1.0)) * mix(0.55, 1.1, hollow);
		sky *= mix(1.0, 0.72, clamp(in_ / (soft * 3.0), 0.0, 1.0));
		vec3 tint = mix(vec3(0.90, 0.85, 0.79), vec3(0.66, 0.57, 0.48), what);
		tint = mix(tint, vec3(0.40, 0.34, 0.285), what * (1.0 - smoothstep(200.0, 3200.0, p.y)) * 0.85);
		// The brown of burnt air in the young head, with a breath of violet.
		tint = mix(tint, vec3(0.60, 0.40, 0.31), (1.0 - what) * exp(-age / 38.0) * 0.80);
		vec3 lit = tint * (vec3(1.32, 1.18, 0.98) * sunny * 1.25 + vec3(0.44, 0.53, 0.68) * sky);
		// Heat shows in the hollows, where the gas is still open to the inside.
		float open = clamp(in_ / soft * 0.8, 0.0, 1.0);
		float core = hot * mix(1.0, 0.25, what) * exp(-pow(length(vec2(length(p.xz) - head.y * 0.45 * smoothstep(3.0, 14.0, age), p.y - head.x)) / (head.y * 0.62), 2.0));
		vec3 fire = mix(vec3(2.6, 0.55, 0.10), vec3(5.5, 4.2, 2.7), smoothstep(0.05, 0.55, hot));
		fire = mix(fire, vec3(1.7, 0.42, 0.42), smoothstep(6.0, 18.0, age) * 0.5);
		// First it is one ball of light. Then it shows only between the billows.
		float ball = smoothstep(0.18, 0.60, hot) * (1.0 - what);
		lit = mix(lit + fire * core * mix(1.0, 9.0, 1.0 - hollow) * (0.5 + open), fire * mix(1.6, 7.0, smoothstep(0.35, 0.95, hot)), ball);
		light += lit * gone * left;
		left *= 1.0 - gone;
		t += step_;
	}
	float alpha = 1.0 - left;
	if (alpha < 0.004) {
		discard;
	}
	// The haze lies low. The head stands above most of it.
	float tall = clamp((from_.y + ray.y * first) / 7000.0, 0.0, 1.0);
	float air = haze_between(first, height) * mix(0.92, 0.22, tall);
	light = mix(light, haze * alpha, air * (1.0 - smoothstep(0.1, 0.5, hot)));
	// The air glows round the fireball at first.
	ALBEDO = light;
	ALPHA = alpha;
	PREMUL_ALPHA_FACTOR = 1.0;
}
