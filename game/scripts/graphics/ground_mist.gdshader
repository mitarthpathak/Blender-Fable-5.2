shader_type fog;
// Low mist lying on the ground of the town and the county road, in patches
// that drift slowly (there is no wind to speak of). Thickest in the first
// half metre above the ground, gone by two metres. Only drawn on High, where
// there is volumetric fog (scripts/graphics/graphics_extras.gd).

uniform sampler3D noise_tex : repeat_enable;
uniform float density = 0.9;
uniform float amount = 1.0;           // the weather: 1 on a foggy night, less on a clear day
uniform float height = 1.8;
uniform vec3 albedo : source_color = vec3(0.82, 0.84, 0.88);
uniform vec3 drift = vec3(0.022, 0.0, 0.009);

// The ground under a point: the town is level at about -0.5; past z 62 the
// county road falls 4.5 cm a metre to the mill yard (projects/03-town/plan.py).
float ground(vec3 p) {
	return -0.45 - 0.045 * clamp(p.z - 62.0, 0.0, 59.0);
}

void fog() {
	float h = WORLD_POSITION.y - ground(WORLD_POSITION);
	float fall = 1.0 - smoothstep(0.0, height, h);
	fall *= smoothstep(-0.3, 0.1, h);
	float n = texture(noise_tex, WORLD_POSITION * vec3(0.035, 0.12, 0.035) + drift * TIME).r;
	float m = texture(noise_tex, WORLD_POSITION * vec3(0.09, 0.2, 0.09) - drift * TIME * 1.8).r;
	float patches = smoothstep(0.38, 0.72, n * 0.7 + m * 0.3);
	float edge = clamp(-SDF / 4.0, 0.0, 1.0);
	DENSITY = density * amount * fall * patches * edge;
	ALBEDO = albedo;
}
