// How much haze lies between the eye and something, from 0 to 1. The haze is thick
// near the ground, so from high up you look down through far less of it.
float haze_between(float dist, float height) {
	float low = 1.0 - exp(-dist / 26000.0);
	float thin = 2500.0 * (1.0 - exp(-height / 2500.0)) / max(height, 1.0);
	float high = 1.0 - exp(-dist / 24000.0 * thin - pow(dist / 74000.0, 2.0));
	return clamp(mix(low, high, smoothstep(2200.0, 5000.0, height)), 0.0, 1.0);
}
