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
// `specular_disabled` used to be in this render mode, and it is why the ground read black exactly where
// it could be seen. The pads beside it are a StandardMaterial3D, which takes the environment's specular
// as well as its diffuse irradiance; a surface that refuses specular takes only the diffuse half, and
// under a sky-lit night environment that is several stops darker — measured on the composition floor at
// 0.27x the luminance of the pad beside it, with the same albedo, the same up-facing normal and the same
// light. The band cue has nothing to do with it (that is `outer_ground_value`, now 1.0, and removing it
// moved the ratio not at all). The ground is one material now: whatever the tiles get, it gets.
shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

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
uniform float ground_roughness : hint_range(0.0, 1.0) = 0.86;
// Ground outside the build band is NOT dimmed. It was, first as a per-hex tile colour and then as a
// factor here, to make distance read — but the cue it served now lives in the build overlay, and in
// continuous mode the dim became a lie: every building's foundation pad covers the surface, so the one
// place a player ever SEES bare surface in a district is exactly where a composition stands — and there
// the floor read as a patch of dirt against its neighbours ("the ground under the new hi-rise sections is
// black compared to the surrounding lighting"). One surface, one value; the band is the overlay's job.
uniform float outer_ground_value : hint_range(0.0, 1.0) = 1.0;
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
