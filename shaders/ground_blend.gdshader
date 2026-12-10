// The continuous ground surface (`ROADMAP.md` §17).
//
// ONE surface per chunk, sampled in WORLD space so two hexes that share an edge sample the same texture
// coordinate along it, and cross-faded between up to three districts by the weights the mesh carries in
// its vertex colour. This is what replaces a tile per hex as the thing that draws the GROUND.
//
// Why it exists: a per-hex tile can only change its district at a hex edge. That is simultaneously the
// stair-step the seam work could not smooth, the reason a boundary cuts across a salt pan on the
// diagonal, and — where a hex carries no surface of its own — the reason single hexes read as HOLES in
// the world rather than as ground. A continuous surface has none of those properties.
//
// What is NOT in this shader, deliberately: the ground detail the per-hex renderer folds into a single
// material (kerbs, painted lines, per-hex value jitter). That is OBJECT work and stays with the objects.
//
// Colour channels: RGB is the district weights (in the order the three samplers are bound), A is the
// build-zone cue — 1 inside the two-hex build band, 0 outside it. The cue is per VERTEX, so a hex keeps
// its own cue and the band's edge stays as crisp as the rules that define it.
shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

uniform sampler2D ground_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// A district with no derived normal map leaves its sampler unset; it is bound to the albedo's own
// surface instead, at zero weight, so the fetch is defined and contributes nothing.
uniform sampler2D normal_a : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_b : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_c : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// World units per texture repeat, and the value lift that puts each district's surface at the same
// brightness as its neighbours (the per-hex materials carry the same two numbers).
uniform float uv_scale_a = 1.15;
uniform float uv_scale_b = 1.15;
uniform float uv_scale_c = 1.15;
uniform float value_a = 1.0;
uniform float value_b = 1.0;
uniform float value_c = 1.0;
uniform float ground_roughness : hint_range(0.0, 1.0) = 0.88;
// Ground outside the build band. It used to be dimmed as a per-hex TILE (0.52 on the tile's colour),
// which is what made an outer block read as a hole: a whole hex dropped to half value with nothing
// continuous around it. Dimming the continuous surface instead reads as distance rather than as absence.
uniform float outer_ground_value : hint_range(0.0, 1.0) = 0.62;
// Diagnostic: draw the district WEIGHTS as colour (red = slot A, green = slot B, blue = slot C) instead
// of the sampled surfaces. A ground that renders black is either a weight that is not there or a texture
// that is not there, and at play zoom the two look identical — this tells them apart in one frame.
uniform float debug_show_weights : hint_range(0.0, 1.0) = 0.0;

varying vec2 ground_uv;
varying vec3 district_weights;
varying float build_cue;

void vertex() {
	district_weights = COLOR.rgb;
	build_cue = COLOR.a;
	// `world_vertex_coords` makes VERTEX world space here, which is the whole point of the projection:
	// the texture has to be a function of WHERE the ground is, not of which hex is drawing it.
	ground_uv = VERTEX.xz;
}

void fragment() {
	float cue = mix(outer_ground_value, 1.0, build_cue);
	vec3 albedo = texture(ground_a, ground_uv * uv_scale_a).rgb * value_a * district_weights.x
		+ texture(ground_b, ground_uv * uv_scale_b).rgb * value_b * district_weights.y
		+ texture(ground_c, ground_uv * uv_scale_c).rgb * value_c * district_weights.z;
	vec3 blended_normal = texture(normal_a, ground_uv * uv_scale_a).rgb * district_weights.x
		+ texture(normal_b, ground_uv * uv_scale_b).rgb * district_weights.y
		+ texture(normal_c, ground_uv * uv_scale_c).rgb * district_weights.z;
	ALBEDO = mix(albedo * cue, district_weights, debug_show_weights);
	NORMAL_MAP = normalize(blended_normal);
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = ground_roughness;
	METALLIC = 0.0;
}
