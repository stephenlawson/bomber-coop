shader_type spatial;
render_mode fog_disabled, ambient_light_disabled, cull_back;
// The flat country, the sea and the airfields. The squares with hills are left out here:
// relief.gdshader draws those by the same rules.
#include "res://shaders/ground.gdshaderinc"
