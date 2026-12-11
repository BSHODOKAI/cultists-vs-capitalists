## AuthoredTileModels
##
## Authored (GLB) replacements for procedural [BiomeTileModels] terrain tiles — the analogue of
## [code]PathView.SANCTUM_GLB_PATH[/code] and EnemyMoverView's Rogue model, for the terrain grid.
##
## The model is **normalized into the hex budget at load time**: uniformly scaled to a target
## height, recentered on the hex and grounded at Y = 0. The normalization is **baked into the
## vertices** so the result is an ordinary [ArrayMesh] that drops straight into the existing
## MultiMesh bucket path — no special-cased per-hex node tree, no per-instance scale.
##
## A tile is authored as a BUILDING only; the ground is still drawn from a procedural
## [BiomeTileModels] "foundation" archetype under it, so the hex is not left as a hole
## (the same reason terrain_view omits the tile under the Sanctum).
##
## The procedural mesh is ALWAYS the fallback: a missing or broken GLB logs an error and the
## caller keeps drawing the procedural tile, so a bad asset degrades instead of vanishing.
class_name AuthoredTileModels
extends RefCounted

## How wide a model may sit, as the radius of its XZ bounding circle. Every terrain tile is ONE hex,
## and geometry past the hex inradius (0.866) is inside a neighbour: the bounding CIRCLE is used so
## the cap cannot be defeated by the yaw rotation below. It only binds a model that is WIDE for its
## height (a flat roadway, a plaza pad); a tower's scale is set by target_height alone.
const FIT_RADIUS := 0.823  # 0.866 apothem * 0.95

## How far below grade a tile may descend before it hangs under the board. A hex's ground prism is
## 0.16 deep and a district's ground is drawn as a surface, so a shaft deeper than this starts to be
## visible from below the board's edge at the fixed camera angle. It is a LOUD warning, not a clamp:
## clamping geometry silently would turn an authoring mistake into a mystery.
const MAX_TILE_DEPTH: float = 0.60
## Below this, a model is treated as having no depth at all (float noise, not a hole).
const DEPTH_EPSILON: float = 0.005
## How tall a PATCH asset (see [method fit_into_patch]) may come out before it is warned about. The
## tallest thing a district stands on its ground today is the twin-spire skyscraper at 2.35, so a block
## past 2.6 stops reading as a neighbour of it and starts reading as a monument.
const PATCH_TALL_WARN: float = 2.6

## archetype_id -> { glb, albedo, normal, orm, target_height, yaw, foundation, fit_radius }
##   target_height : world height the model is scaled to (the procedural read it replaces).
##   yaw           : rotation that presents the model's front to the fixed game camera.
##   foundation    : procedural archetype drawn under the model ("" = no ground).
##   fit_radius    : optional width cap (default FIT_RADIUS); 0.0 disables the cap.
const TILES: Dictionary = {
	"skyscraper_monolith": {
		"glb": "res://assets/generated/models/tile_skyscraper_monolith_v2.glb",
		"albedo": "res://assets/generated/models/tile_skyscraper_monolith_v2_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_skyscraper_monolith_v2_normal.png",
		"orm": "res://assets/generated/models/tile_skyscraper_monolith_v2_orm.png",
		# The procedural monolith (shaft + penthouse + spire) reads ~2.25 tall; match its weight.
		"target_height": 2.25,
		# Camera never orbits (yaw 45, pitch 35): PI*0.25 presents a Blender -Y front to it.
		"yaw": PI * 0.25,
		"foundation": "block_foundation",
	},
	"skyscraper_stepped": {
		"glb": "res://assets/generated/models/tile_skyscraper_stepped.glb",
		"albedo": "res://assets/generated/models/tile_skyscraper_stepped_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_skyscraper_stepped_normal.png",
		"orm": "res://assets/generated/models/tile_skyscraper_stepped_orm.png",
		"target_height": 2.05,
		"yaw": PI * 0.25,
		"foundation": "block_foundation",
	},
	"skyscraper_twin_spire": {
		"glb": "res://assets/generated/models/tile_skyscraper_twin_spire.glb",
		"albedo": "res://assets/generated/models/tile_skyscraper_twin_spire_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_skyscraper_twin_spire_normal.png",
		"orm": "res://assets/generated/models/tile_skyscraper_twin_spire_orm.png",
		# Two spires from a shared podium: the tallest of the three block variants.
		"target_height": 2.35,
		"yaw": PI * 0.25,
		"foundation": "block_foundation",
	},
	"skyscraper_helipad": {
		"glb": "res://assets/generated/models/tile_skyscraper_helipad.glb",
		"albedo": "res://assets/generated/models/tile_skyscraper_helipad_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_skyscraper_helipad_normal.png",
		"orm": "res://assets/generated/models/tile_skyscraper_helipad_orm.png",
		# Squat and broad rather than tall: the outrigger pad wants width, not height.
		"target_height": 1.95,
		"yaw": PI * 0.25,
		"foundation": "block_foundation",
	},
	# --- PATCH BLOCKS ------------------------------------------------------------------------------
	# A patch block is the same GLB a district tile draws, fitted to an AUTHORED WIDTH instead of to a
	# hex (`fit_into_patch`) and placed by a kit (`PatchKitData`) at offsets the kit chooses. Its
	# silhouette therefore crosses hex edges, it carries no foundation, and the hex it stands over keeps
	# its own cleared ground. The ids are take-free and distinct from the tile ids on purpose: the same
	# asset registered twice, once per dressing, is the honest way to say "this mesh is a surface here
	# and a freestanding building there".
	"commercial_block": {
		"glb": "res://assets/generated/models/tile_commercial_district.glb",
		"albedo": "res://assets/generated/models/tile_commercial_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_commercial_district_normal.png",
		"orm": "res://assets/generated/models/tile_commercial_district_orm.png",
		"biome": "urban_center",
		# 1.75 wide: the tile fits this same mesh to 0.90 tall, which is roughly 1.05 across, so as a
		# patch block it stands ~1.5 — a mid-rise beside the kit's 1.36-tall hero block, not a monument.
		"target_width": 1.75,
		"yaw": PI * 0.25,
	},
	"residential_block": {
		"glb": "res://assets/generated/models/tile_residential_district.glb",
		"albedo": "res://assets/generated/models/tile_residential_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_residential_district_normal.png",
		"orm": "res://assets/generated/models/tile_residential_district_orm.png",
		"biome": "urban_center",
		# Kept narrow (1.35) because this mesh is the tall one of the three: fitted by width it lands
		# ~1.65, so the low wide shed and this thin tenement give a composed row a skyline.
		"target_width": 1.35,
		"yaw": PI * 0.25,
	},
	"industrial_block": {
		"glb": "res://assets/generated/models/tile_industrial_district.glb",
		"albedo": "res://assets/generated/models/tile_industrial_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_industrial_district_normal.png",
		"orm": "res://assets/generated/models/tile_industrial_district_orm.png",
		"biome": "urban_center",
		# 1.95 wide, and it is the widest of the kit's blocks — which is what `block_width` in the kit
		# has to name, or the footprint would leave its corners unreserved. Fitted by width it is only
		# ~0.5 tall: the shed in the middle of the row.
		"target_width": 1.95,
		"yaw": PI * 0.25,
	},
	"basin_gantry_block": {
		"glb": "res://assets/generated/models/tile_basin_pump_gantry.glb",
		"albedo": "res://assets/generated/models/tile_basin_pump_gantry_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_basin_pump_gantry_normal.png",
		"orm": "res://assets/generated/models/tile_basin_pump_gantry_orm.png",
		"biome": "cooling_basin",
		# The tall element of the basin's works cluster: ~1.7 at 1.9 wide, where its tile dressing is 1.15.
		"target_width": 1.9,
		"yaw": PI * 0.5,
	},
	"basin_works_block": {
		"glb": "res://assets/generated/models/tile_basin_cooling_works.glb",
		"albedo": "res://assets/generated/models/tile_basin_cooling_works_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_basin_cooling_works_normal.png",
		"orm": "res://assets/generated/models/tile_basin_cooling_works_orm.png",
		"biome": "cooling_basin",
		"target_width": 2.4,
		"yaw": PI * 0.25,
	},
	"basin_pan_block": {
		"glb": "res://assets/generated/models/tile_basin_salt_plates.glb",
		"albedo": "res://assets/generated/models/tile_basin_salt_plates_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_basin_salt_plates_normal.png",
		"orm": "res://assets/generated/models/tile_basin_salt_plates_orm.png",
		"biome": "cooling_basin",
		# The WIDEST block of the basin kit (2.6), and therefore the number `basin_works_kit.block_width`
		# has to name. Fitted by width it is only ~0.7 tall: the evaporating pan the works stand in.
		"target_width": 2.6,
		"yaw": 0.0,
	},
	"commercial_district": {
		"glb": "res://assets/generated/models/tile_commercial_district.glb",
		"albedo": "res://assets/generated/models/tile_commercial_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_commercial_district_normal.png",
		"orm": "res://assets/generated/models/tile_commercial_district_orm.png",
		# Districts are BUILDABLE ground: kept low so the block reads as a city block walked past,
		# never occluding the lane (a tower placed here replaces the block with a street lot).
		"target_height": 0.90,
		"yaw": PI * 0.25,
		"foundation": "street_foundation",
	},
	"industrial_district": {
		"glb": "res://assets/generated/models/tile_industrial_district.glb",
		"albedo": "res://assets/generated/models/tile_industrial_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_industrial_district_normal.png",
		"orm": "res://assets/generated/models/tile_industrial_district_orm.png",
		"target_height": 0.85,
		"yaw": PI * 0.25,
		"foundation": "street_foundation",
	},
	"residential_district": {
		"glb": "res://assets/generated/models/tile_residential_district.glb",
		"albedo": "res://assets/generated/models/tile_residential_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_residential_district_normal.png",
		"orm": "res://assets/generated/models/tile_residential_district_orm.png",
		# Tenements stack higher than the other blocks; still well under the tower cap.
		"target_height": 0.98,
		"yaw": PI * 0.25,
		"foundation": "street_foundation",
	},
	"plaza_district": {
		"glb": "res://assets/generated/models/tile_plaza_district.glb",
		"albedo": "res://assets/generated/models/tile_plaza_district_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_plaza_district_normal.png",
		"orm": "res://assets/generated/models/tile_plaza_district_orm.png",
		# Fountain, benches and the ad totem: an open plaza, so it stays low and reads by breadth.
		"target_height": 0.85,
		"yaw": PI * 0.25,
		"foundation": "street_foundation",
	},
	# --- Ground tiles -------------------------------------------------------------------------
	# NOTE: the roadway is NOT authored any more. The old `road_tile` GLB was a narrow Z-aligned band
	# whose baked cyan lane markings were the loudest thing on the board, and path hexes are never
	# rotated, so its band never followed the road. A path hex now draws the procedural `road_tile`
	# (BiomeTileModels._build_road_tile), which is its PAVEMENT, and PathView lays the shaped
	# carriageway over it (RoadTileModels). These three lots are SURFACES, not objects: their footprint is what matters, so the width
	# cap sets their scale and target_height is only an unreachable upper bound (the boot line names
	# them WIDTH-CAPPED).
	"street_lot_crosswalk": {
		"glb": "res://assets/generated/models/tile_street_lot_crosswalk.glb",
		"albedo": "res://assets/generated/models/tile_street_lot_crosswalk_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_street_lot_crosswalk_normal.png",
		"orm": "res://assets/generated/models/tile_street_lot_crosswalk_orm.png",
		"target_height": 0.30,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"albedo_tint": Color(0.74, 0.76, 0.80),
		"foundation": "street_foundation",
	},
	"street_lot_plaza": {
		"glb": "res://assets/generated/models/tile_street_lot_plaza.glb",
		"albedo": "res://assets/generated/models/tile_street_lot_plaza_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_street_lot_plaza_normal.png",
		"orm": "res://assets/generated/models/tile_street_lot_plaza_orm.png",
		# Its lamp post makes this model tall for its width, so a low target lets the HEIGHT term
		# bind and shrink the whole pad into the middle of the hex. The target is set high enough
		# that the width cap takes over and the pad fills its hex (the lamp lands ~0.8 tall).
		"target_height": 0.90,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"foundation": "street_foundation",
	},
	"street_lot_utility": {
		"glb": "res://assets/generated/models/tile_street_lot_utility.glb",
		"albedo": "res://assets/generated/models/tile_street_lot_utility_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_street_lot_utility_normal.png",
		"orm": "res://assets/generated/models/tile_street_lot_utility_orm.png",
		"target_height": 0.30,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"foundation": "street_foundation",
	},
	# --- The Cooling Basin kit (2026-12) --------------------------------------------------------
	# The Basin is the EMPTY district -- "Empty where the Write-Off Belt is crowded, because
	# extraction is still running". So its BUILDABLE dressing is ground, never buildings (chalk pan,
	# gravel, intake collars), and its BLOCKED hexes are the works that still stand (a cooling tower,
	# a dead canal, a pump gantry) rather than skyscrapers. Every entry names its own `biome`, or the
	# biome filter would leave the kit unused and the district drawn from the procedural fallback.
	"basin_salt_plates": {
		"glb": "res://assets/generated/models/tile_basin_salt_plates.glb",
		"biome": "cooling_basin",
		# RELIEF, not material: it wears the district's own chalk pan maps, so the plates read as a
		# tablet of cracked crust inside the same lakebed rather than as a darker patch of something
		# else dropped on it. The pile is SQUASHED rather than shrunk (`squash_y`) so the footprint stays
		# hex-filling while the relief flattens to a sheet. Flat normals are mandatory for a surface (the
		# relief comes from the derived normal map) — and they are also what makes the squash free.
		"albedo": "res://assets/generated/surface_basin_salt_pan_chalk.png",
		"normal": "res://assets/generated/surface_basin_salt_pan_chalk_normal.png",
		"orm": "res://assets/generated/surface_basin_salt_pan_chalk_orm.png",
		"target_height": 0.60,
		"squash_y": 0.60,
		"uv_scale": 0.33,
		"world_uv": true,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"albedo_tint": Color(0.92, 0.92, 0.90),
		"foundation": "district_ground",
	},
	"basin_gravel_flats": {
		"glb": "res://assets/generated/models/tile_basin_gravel_flats.glb",
		"albedo": "res://assets/generated/surface_basin_salt_pan_chalk.png",
		"normal": "res://assets/generated/surface_basin_salt_pan_chalk_normal.png",
		"orm": "res://assets/generated/surface_basin_salt_pan_chalk_orm.png",
		"biome": "cooling_basin",
		# The same treatment, squashed harder: gravel is a low spread of scree in the pan.
		"target_height": 0.50,
		"squash_y": 0.45,
		"uv_scale": 0.33,
		"world_uv": true,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"albedo_tint": Color(0.92, 0.92, 0.90),
		"foundation": "district_ground",
	},
	"basin_intake_ring": {
		"glb": "res://assets/generated/models/tile_basin_intake_ring.glb",
		"albedo": "res://assets/generated/models/tile_basin_intake_ring_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_basin_intake_ring_normal.png",
		"orm": "res://assets/generated/models/tile_basin_intake_ring_orm.png",
		"biome": "cooling_basin",
		# Raised collar and grate over an apron of plates: still mostly a SURFACE, so it keeps flat
		# normals like the street lots (their lamp post sets the precedent) and reads by its breadth.
		"target_height": 0.70,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"albedo_tint": Color(0.88, 0.88, 0.86),
		"foundation": "district_ground",
	},
	# The intake SHAFT replaces the ring in the Basin's ground list. The ring's own baked grate spans its
	# bore — measured in tile space: a dense plate from r 0.013 out to r 0.47 at y 0.23, with the model's
	# floor at 0.03 — so the collar read as plugged and dead-ended ("just empty"), and no cavity can be
	# built inside it without cutting that plate out. Its geometry stays registered because the crust
	# look is worth keeping: this tile borrows the ring's own maps and rebuilds the mouth by hand, open,
	# with a real descent (see TileCavityBuilder for why a cavity can never come from image-to-3D).
	"basin_intake_shaft": {
		"procedural": "intake_shaft",
		# The district's own chalk pan: the lip IS the ground here (the tile fills the hex), so it has to
		# read as the same lakebed with a hole in it, not as a fitting bolted on top of it.
		"albedo": "res://assets/generated/surface_basin_salt_pan_chalk.png",
		"normal": "res://assets/generated/surface_basin_salt_pan_chalk_normal.png",
		"orm": "res://assets/generated/surface_basin_salt_pan_chalk_orm.png",
		"biome": "cooling_basin",
		"target_height": 0.16,
		# The interior's depth darkening, rust rungs and cold green water are vertex colours multiplied
		# into the crust albedo: one material, one MultiMesh, no second surface.
		"vertex_colors": true,
		# The SAME value as the pan it sits in (the ground surface runs at 0.98): at 0.88 the lip was a
		# visibly darker hexagon, and a darker hexagon with a hole in it is a washer. It should read as
		# the district's own ground with a hole through it, so it wears the pan's texture at full value.
		"albedo_tint": Color(1.0, 1.0, 1.0),
		# DEPTH: the shaft descends to −0.40, so the surface plane is the model's own Y = 0 (the lip's
		# underside) and it lands on the hex floor. No foundation: a slab's top face sits at Y = 0 and
		# would cap the shaft — and none is needed, because the lip fills the hex edge to edge, which is
		# what makes this an ordinary ground variant instead of a landmark that owns its floor. No `lift`
		# either: with no foundation there is no ground under it to z-fight (that is what `lift` is for).
		"grade_y": 0.0,
		"foundation": "",
		# The ground's own projection, for the same reason the plates use it: the cracks have to run through
		# the lip at the pan's scale, or the hole reads as a fitted plate again.
		"uv_scale": 0.33,
		"world_uv": true,
		"build": {
			"rim_height": 0.16,
			"bore_radius": 0.45,
			"floor_y": -0.40,
			"water_y": -0.375,
		},
	},
	"basin_cooling_works": {
		"glb": "res://assets/generated/models/tile_basin_cooling_works.glb",
		"albedo": "res://assets/generated/models/tile_basin_cooling_works_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_basin_cooling_works_normal.png",
		"orm": "res://assets/generated/models/tile_basin_cooling_works_orm.png",
		"biome": "cooling_basin",
		# An OBJECT (a tapered tower with louvres, a fan deck and a nest of pipework), so it keeps its
		# geometric normals. Deliberately under the skyline of a corporate block: the Basin's obstacles
		# are industry, not glass towers.
		"target_height": 1.40,
		"yaw": PI * 0.25,
		"foundation": "district_ground",
	},
	"basin_intake_canal": {
		"glb": "res://assets/generated/models/tile_basin_intake_canal.glb",
		"albedo": "res://assets/generated/models/tile_basin_intake_canal_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_basin_intake_canal_normal.png",
		"orm": "res://assets/generated/models/tile_basin_intake_canal_orm.png",
		"biome": "cooling_basin",
		# A walled channel: wide for its height, so the width cap fills the hex and it lands low. That
		# is the read -- a dead canal is an obstacle you can see over, not a landmark you navigate by.
		"target_height": 0.62,
		"yaw": PI * 0.25,
		"foundation": "district_ground",
	},
	"basin_pump_gantry": {
		"glb": "res://assets/generated/models/tile_basin_pump_gantry.glb",
		"albedo": "res://assets/generated/models/tile_basin_pump_gantry_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_basin_pump_gantry_normal.png",
		"orm": "res://assets/generated/models/tile_basin_pump_gantry_orm.png",
		"biome": "cooling_basin",
		# A skeleton frame: the tallest thing in the district, and the one blocked hex that can still
		# be read from across it.
		"target_height": 1.55,
		"yaw": PI * 0.25,
		"foundation": "district_ground",
	},
	# --- Seam markers ------------------------------------------------------------------------------
	# TEMPORARY, and marked as such on purpose: the placeholder that proves the seam channel
	# (`BiomeData.seam_archetypes` + `DistrictMap.is_within_band`) puts tiles on the boundary before
	# any seam prop is generated. A placeholder that reused a district's own tile could not be
	# distinguished from that district's ground in a capture, and the channel's whole subject is WHERE
	# its tiles stand — so this one draws the district's own surface with a hard dark bar across it.
	#
	# Phase B replaces every use of it with an authored prop (a storm drain becoming an intake canal, a
	# loading yard becoming a salvage stack). It stays registered afterwards as the fallback for a seam
	# prop whose GLB is missing — the same degrade-visibly rule the rest of the kit follows — and it is
	# what makes the guard rule "a seam prop is its own archetype, never a district tile" checkable.
	"seam_marker_basin": {
		"procedural": "seam_marker",
		"albedo": "res://assets/generated/surface_basin_salt_pan_chalk.png",
		"normal": "res://assets/generated/surface_basin_salt_pan_chalk_normal.png",
		"orm": "res://assets/generated/surface_basin_salt_pan_chalk_orm.png",
		"biome": "cooling_basin",
		"target_height": 0.020,
		# An ordinary GROUND tile, not a ground replacement: the district's own slab is drawn under it (and
		# already wears the surface), and the plate above wears the same map through the same projection, so
		# the two read as one surface with a bar lying across it.
		"foundation": "district_ground",
		# The district's own projection and scale, so the plate IS the pan the bar lies on.
		"uv_scale": 0.33,
		"world_uv": true,
		# The bar's colour is a vertex colour: one material, one MultiMesh, no second surface.
		"vertex_colors": true,
	},
	# --- The seam props (2026-12) -----------------------------------------------------------------
	# The real props for the terrain seam (`ROADMAP.md` §16: "a short seam of shared props"), which
	# `BiomeData.seam_pair_archetypes` places along a district BOUNDARY: the same piece of civic
	# infrastructure at two stations of decay, so the ground says the place changed instead of cutting
	# between two palettes.
	#
	# The `seam_` prefix is load-bearing, not decoration. A seam prop must be its OWN archetype — never
	# an entry of the district's `district_types`, `unbuildable_variants`, `street_lot_variants` or
	# `feature_archetypes` — or "wearing a seam prop" and "wearing that district's ground" are one
	# answer, and neither a player nor `test_terrain_biome_resolution::test_08` could tell the band from
	# the district interior. (`seam_marker_basin` above keeps that prefix for the same reason.)
	#
	# Every one of these is a GROUND archetype: `foundation: "district_ground"` puts the district's own
	# slab under it, and being drawn on a buildable hex it is replaced by a street lot the moment a tower
	# is built there (the tower check precedes the seam branch in `resolve_archetype_for_hex`).
	"seam_city_storm_drain": {
		"glb": "res://assets/generated/models/tile_seam_city_storm_drain.glb",
		"albedo": "res://assets/generated/models/tile_seam_city_storm_drain_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_seam_city_storm_drain_normal.png",
		"orm": "res://assets/generated/models/tile_seam_city_storm_drain_orm.png",
		"biome": "urban_center",
		# A headwall and its kerb apron: still mostly a SURFACE over its own base, so it takes flat
		# normals like the intake ring and the street lots — the generator's baked up-normals point DOWN
		# on a flat pad, which renders it near-black (the kit's seven-call trap).
		"target_height": 0.85,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"albedo_tint": Color(0.78, 0.80, 0.84),
		"foundation": "district_ground",
	},
	"seam_city_loading_bay": {
		"glb": "res://assets/generated/models/tile_seam_city_loading_bay.glb",
		"albedo": "res://assets/generated/models/tile_seam_city_loading_bay_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_seam_city_loading_bay_normal.png",
		"orm": "res://assets/generated/models/tile_seam_city_loading_bay_orm.png",
		"biome": "urban_center",
		# A poured pad with dock furniture on it: the flattest of the four, and the target is
		# deliberately unreachable so the WIDTH cap sets the scale and the pad fills its hex.
		"target_height": 0.90,
		"yaw": PI * 0.25,
		"flat_normals": true,
		"albedo_tint": Color(0.78, 0.80, 0.86),
		"foundation": "district_ground",
	},
	"seam_basin_intake_canal": {
		"glb": "res://assets/generated/models/tile_seam_basin_intake_canal.glb",
		"albedo": "res://assets/generated/models/tile_seam_basin_intake_canal_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_seam_basin_intake_canal_normal.png",
		"orm": "res://assets/generated/models/tile_seam_basin_intake_canal_orm.png",
		"biome": "cooling_basin",
		# Cracked headwall, salt lip and an open flume: built geometry with real relief, so it keeps its
		# own normals (the same call the kit's own blocked-hex canal makes) and reads by its shape.
		"target_height": 0.75,
		"yaw": PI * 0.25,
		"albedo_tint": Color(0.90, 0.90, 0.88),
		"foundation": "district_ground",
	},
	# The crossing's GATE, and the same pump gantry the works cluster uses (`basin_gantry_block`): one GLB
	# registered twice says honestly what it is in each place — a works block among other blocks, and here
	# the gate that straddles the canal one hex inside the seam. It exists so a two-hex run has two
	# DIFFERENT pieces on it; two copies of the canal read as a spillway built twice.
	"seam_basin_gate": {
		"glb": "res://assets/generated/models/tile_basin_pump_gantry.glb",
		"albedo": "res://assets/generated/models/tile_basin_pump_gantry_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_basin_pump_gantry_normal.png",
		"orm": "res://assets/generated/models/tile_basin_pump_gantry_orm.png",
		"biome": "cooling_basin",
		"target_height": 0.95,
		"yaw": PI * 0.5,
		"albedo_tint": Color(0.92, 0.92, 0.90),
		"foundation": "district_ground",
	},
	"seam_belt_salvage_stack": {
		"glb": "res://assets/generated/models/tile_seam_belt_salvage_stack.glb",
		"albedo": "res://assets/generated/models/tile_seam_belt_salvage_stack_texture_20250901.png",
		"normal": "res://assets/generated/models/tile_seam_belt_salvage_stack_normal.png",
		"orm": "res://assets/generated/models/tile_seam_belt_salvage_stack_orm.png",
		"biome": "write_off_belt",
		# The one TALL one: a heap of scrap under a short jib. Its target is reachable, so the height term
		# binds and it lands near 1.0 — well inside the tile ceiling, and the jib is what carries the read
		# at play zoom.
		"target_height": 1.05,
		"yaw": PI * 0.25,
		"albedo_tint": Color(0.84, 0.82, 0.78),
		"foundation": "district_ground",
	},
	# A PATCH BLOCK — the first terrain object authored to a FOOTPRINT instead of to a hex
	# (`ROADMAP.md` §17). It declares `target_width` rather than `target_height`, so it is sized by its
	# long side and nothing clamps it into the hex inradius; its walls meet grade with no pad of any kind,
	# so the continuous ground runs under and around it and its silhouette cuts across hex edges.
	#
	# It is NOT a per-hex archetype: no `BiomeData` lists it, so the chunk builder never places one. Who
	# places it is the layout (`PatchLayout`, next), which is where offsets, rotations and the hexes the
	# block actually occupies get decided.
	"city_block": {
		"glb": "res://assets/generated/models/city_block_b.glb",
		"albedo": "res://assets/generated/models/city_block_b_texture_20250901.png",
		"normal": "res://assets/generated/models/city_block_b_normal.png",
		"orm": "res://assets/generated/models/city_block_b_orm.png",
		"biome": "urban_center",
		# 2.2 world units on the long side: 1.27 hexes across, so a placed block overhangs the hex it
		# stands on and has to be composed with its neighbours rather than slotted in one at a time.
		# Take B measures 2.41:1 wide-to-deep and lands 1.36 tall here — a street row beside the
		# district's 0.9-1.4-tall tiles rather than a monument over them.
		"target_width": 2.2,
		"yaw": PI * 0.25,
		# The city kit's tiles run 0.74..0.92 of their albedo, and this is a multiply. Take A measured
		# this as a brightness lever and it is NOT one — a multiply cannot dim a lit window, which is why
		# take B was redrawn with the windows dark instead. It still sits a hair off the kit's own value,
		# so it keeps a light cool tint rather than none.
		"albedo_tint": Color(0.92, 0.93, 0.95),
	},
}

static var _cache: Dictionary = {}

## Which biome the kit in [constant TILES] belongs to. **A tile may only be drawn on ground of its own
## biome.** Every tile registered so far is part of the Urban Center kit, so this is the default for an
## entry that does not say otherwise; a second district's kit sets `"biome"` in its own entry.
##
## The filter is load-bearing rather than tidiness: a new district's `BiomeData` starts by reusing the
## existing archetype ids (that is how a district gets ground at all before its own kit exists), and
## without this the Cooling Basin would grow urban skyscrapers over its own salt flats.
const TILE_BIOME: String = "urban_center"


static func has_authored(archetype_id: String) -> bool:
	return TILES.has(archetype_id)


## True when [param archetype_id] is authored AND belongs to [param biome_id]. An EMPTY
## [param biome_id] means "do not judge the biome" — the icon renderer, the ghost preview and the
## capture harness ask for an archetype without knowing where it will end up standing.
## Builds every registered tile's mesh, baked parts, grade hint and material NOW, and reports how many.
##
## The same rule the procedural tiles and the ground surfaces already follow: a GLB is measured, fitted,
## baked and materialised on FIRST USE, and first use is the frame the camera first reaches that district
## — mid-pan, which is where it reads as a stutter rather than as loading. The pan profile named exactly
## these three (`measure_grade_hint`, `bake_parts`, `_build_material`) as its remaining script cost.
##
## Deterministic order: the same work in the same sequence for every run, so a capture is reproducible.
static func prewarm() -> int:
	var keys: Array = TILES.keys()
	keys.sort()
	var built: int = 0
	for k: Variant in keys:
		var id: String = String(k)
		var entry: Dictionary = TILES[k] as Dictionary
		var biome: String = String(entry.get("biome", ""))
		if not get_entry(id, biome).is_empty():
			built += 1
	return built


static func is_authored_for_biome(archetype_id: String, biome_id: String = "") -> bool:
	if not TILES.has(archetype_id):
		return false
	if biome_id.is_empty():
		return true
	return String((TILES[archetype_id] as Dictionary).get("biome", TILE_BIOME)) == biome_id


static func clear_cache() -> void:
	_cache.clear()


## Returns { mesh: ArrayMesh, material: Material, foundation: String }, or {} when the archetype is
## not authored, is authored for a DIFFERENT biome than [param biome_id], or its GLB is unavailable
## (in which case a procedural fallback is expected).
static func get_entry(archetype_id: String, biome_id: String = "") -> Dictionary:
	if not is_authored_for_biome(archetype_id, biome_id):
		return {}
	if _cache.has(archetype_id):
		return _cache[archetype_id] as Dictionary
	var entry: Dictionary = _build_entry(archetype_id)
	_cache[archetype_id] = entry
	return entry


## Builds a tile whose geometry is authored in code (a cavity, a shaft mouth). The builder works in
## tile-local units already, so nothing is scaled or fitted here — but the entry still goes through the
## same accounting as an authored one (foundation, target height, depth 0) so every downstream consumer
## and every guard treats the two identically.
static func _build_procedural_entry(archetype_id: String, cfg: Dictionary) -> Dictionary:
	var builder_id: String = String(cfg["procedural"])
	var mesh: ArrayMesh = TileCavityBuilder.build(builder_id, cfg.get("build", {}) as Dictionary)
	if mesh == null or mesh.get_surface_count() == 0 or mesh.get_faces().is_empty():
		push_error("AuthoredTileModels: procedural builder '%s' for '%s' produced no geometry." % [builder_id, archetype_id])
		return {}
	var material: Material = _build_material(cfg, archetype_id)
	var aabb: AABB = mesh.get_aabb()
	# Authored at grade ALREADY — the builder writes in tile units (Y up, hex floor at Y = 0) — so
	# nothing is fitted and nothing is lifted. The depth is still reported, because "how far below its
	# own ground does this reach" is what the guards and the docs are written in terms of.
	var depth: float = maxf(-aabb.position.y, 0.0)
	print("[AuthoredTileModels] '%s': procedural '%s', %.0f tris, size %s, above grade %.2f (target %.2f), depth %.2f" % [
		archetype_id, builder_id, _tri_count(mesh), str(aabb.size), aabb.end.y,
		float(cfg.get("target_height", aabb.size.y)), depth])
	return {
		"mesh": mesh,
		"material": material,
		"foundation": String(cfg.get("foundation", "")),
		"target_height": float(cfg.get("target_height", aabb.end.y)),
		"capped": false,
		"depth": depth,
		"lift": 0.0,
		"procedural": builder_id,
	}


static func _build_entry(archetype_id: String) -> Dictionary:
	var cfg: Dictionary = TILES[archetype_id]
	# PROCEDURAL entries have no GLB on purpose. A cavity cannot come from image-to-3D at all — the
	# interior is occluded, so every reconstruction closes it (see TileCavityBuilder) — and a
	# hand-authored interior is already in hex units, so it needs no fit pass either.
	if cfg.has("procedural"):
		return _build_procedural_entry(archetype_id, cfg)
	var glb_path: String = String(cfg["glb"])
	# Type-hint-free exists(): a hinted exists(path, "PackedScene") can be FALSE for an imported
	# .glb in an exported build even when the scene is present (the Sanctum's documented trap).
	if not ResourceLoader.exists(glb_path):
		push_error("AuthoredTileModels: no GLB for '%s' at %s -- keeping the procedural tile." % [archetype_id, glb_path])
		return {}
	var scene: PackedScene = load(glb_path) as PackedScene
	if scene == null:
		push_error("AuthoredTileModels: failed to load %s -- keeping the procedural tile." % glb_path)
		return {}

	var probe: Node = scene.instantiate()
	var parts: Array = []
	_walk(probe, Transform3D.IDENTITY, parts)
	if parts.is_empty():
		push_error("AuthoredTileModels: %s has no mesh instances -- keeping the procedural tile." % glb_path)
		probe.free()
		return {}

	var bounds: AABB = _bounds_of(parts)
	if bounds.size.y <= 0.0001:
		push_error("AuthoredTileModels: %s has no height -- keeping the procedural tile." % glb_path)
		probe.free()
		return {}

	var target_h: float = float(cfg.get("target_height", 2.0))
	var fit_r: float = float(cfg.get("fit_radius", FIT_RADIUS))
	# `grade_y`: the model-space Y of this tile's SURFACE plane. Declared only by tiles with DEPTH —
	# a shaft, an open fissure, a sunken trench — where the model's lowest point is the bottom of the
	# hole rather than the ground it sits in. `measure_grade_hint` suggests the value.
	var grade_y: float = float(cfg.get("grade_y", NAN))
	var lift: float = float(cfg.get("lift", 0.0))
	var squash_y: float = float(cfg.get("squash_y", 1.0))
	# A PATCH asset declares a width and takes no hex clamp; a tile declares a height and is fitted into
	# one hex. Two fits, one entry shape, and which one runs is the entry's own declaration.
	var is_patch: bool = cfg.has("target_width")
	var fit: Dictionary = fit_into_patch(parts, float(cfg["target_width"]), float(cfg.get("yaw", 0.0)), grade_y, lift) \
		if is_patch \
		else fit_into_hex(parts, target_h, fit_r, float(cfg.get("yaw", 0.0)), grade_y, lift, squash_y)

	var material: Material = _build_material(cfg, archetype_id)

	var mesh: ArrayMesh = bake_parts(parts, fit["xform"], material, bool(cfg.get("flat_normals", false)))
	var depth: float = float(fit["depth"])
	# Measured BEFORE the probe is freed: the hint walks the parts' meshes, and a freed MeshInstance3D
	# crashes the read (it did, once).
	var hint: float = measure_grade_hint(parts, bounds)
	var foundation: String = String(cfg.get("foundation", ""))
	if depth > DEPTH_EPSILON and not foundation.is_empty():
		# A depth tile carries its OWN ground: the hex's foundation is drawn as a solid slab whose top
		# face sits exactly at Y = 0, so a foundation over a hole CAPS it and the shaft renders as a
		# decal again — the exact artifact this capability exists to remove. Dropped here rather than
		# trusted, and loud, because the wrong picture is silent otherwise.
		push_error("AuthoredTileModels: '%s' has %.2f of depth and a foundation ('%s'); a foundation caps the hole, so it is not drawn." % [archetype_id, depth, foundation])
		foundation = ""
	if depth > MAX_TILE_DEPTH:
		push_warning("AuthoredTileModels: '%s' descends %.2f below grade, past the %.2f cap — it will hang under the board." % [archetype_id, depth, MAX_TILE_DEPTH])
	probe.free()

	if is_patch:
		print("[AuthoredTileModels] '%s': PATCH, %.0f tris, source size %s -> scaled x%.3f to %.2f wide (target %.2f), %.2f tall, grade hint %.3f" % [
			archetype_id, _tri_count(mesh), str(bounds.size), float(fit["scale"]),
			float(cfg["target_width"]), float(cfg["target_width"]), mesh.get_aabb().size.y, hint])
	elif depth > DEPTH_EPSILON:
		print("[AuthoredTileModels] '%s': %.0f tris, source size %s -> scaled x%.3f, above grade %.2f (target %.2f), DEPTH %.2f%s, grade plane on Y=0, grade hint was %.3f" % [
			archetype_id, _tri_count(mesh), str(bounds.size), float(fit["scale"]),
			mesh.get_aabb().size.y - depth, target_h, depth,
			", WIDTH-CAPPED" if bool(fit["capped"]) else "", hint])
	else:
		print("[AuthoredTileModels] '%s': %.0f tris, source size %s -> scaled x%.3f to h=%.2f (target %.2f%s, grade hint %.3f)" % [
			archetype_id, _tri_count(mesh), str(bounds.size), float(fit["scale"]), mesh.get_aabb().size.y, target_h,
			", WIDTH-CAPPED" if bool(fit["capped"]) else "", hint])

	return {
		"mesh": mesh,
		"material": material,
		"foundation": foundation,
		"target_height": mesh.get_aabb().size.y if is_patch else target_h,
		"capped": bool(fit["capped"]),
		"depth": depth,
		"lift": lift,
		"patch": is_patch,
	}


## The shared hex-fit: a uniform scale that makes the model fit inside ONE hex, then a recentre on the
## hex and a grounding of the base at Y = 0. Two terms, and the SMALLER wins:
##   * the HEIGHT target (`target_height / bounds.size.y`), and
##   * the WIDTH cap, the model's XZ bounding CIRCLE against `fit_radius` (the hex inradius, 0.866,
##     minus a hair). The circle, not the AABB, so the `yaw` cannot rotate a corner out past it.
## `capped` reports which term bound. A tower is sized by its height; a WIDE, FLAT tile (a roadway, a
## plaza pad, a fenced lot) is sized by its footprint, so "scale to 0.9 tall" cannot turn a 3:1 slab
## into a barge across three neighbours.
##
## `AuthoredTileModels._build_entry` uses this for every terrain tile and `SanctumModel` uses it for
## the single-hex Sanctum, so "fits in one hex" has exactly one definition in this project. Returns
## { xform, scale, capped }.
static func fit_into_hex(
	parts: Array,
	target_height: float,
	fit_radius: float,
	yaw: float,
	grade_y: float = NAN,
	lift: float = 0.0,
	squash_y: float = 1.0
) -> Dictionary:
	var bounds: AABB = _bounds_of(parts)
	# GRADE: the model-space Y that must land on world Y = 0 — the tile's SURFACE plane. Every tile
	# before this had its base AT grade, so the default (the model's lowest point) is byte-identical to
	# the old behaviour. A tile with DEPTH (a shaft, an open fissure, a sunken trench) declares its own
	# grade, and then the geometry below it is the hole rather than a mistake.
	var grade: float = bounds.position.y if is_nan(grade_y) else grade_y
	var depth_model: float = maxf(grade - bounds.position.y, 0.0)
	# The scale is set by what stands ABOVE grade. Deriving it from the full extent — the old rule —
	# made a deep tile eat its own height budget: a 0.6-tall tile with a 0.5-deep shaft scaled as if it
	# were 1.1 tall, so its surface came out at half the intended height.
	var above: float = maxf(bounds.end.y - grade, 0.0001)
	var s: float = target_height / above
	var half_diag: float = 0.5 * sqrt(bounds.size.x * bounds.size.x + bounds.size.z * bounds.size.z)
	var capped := false
	if fit_radius > 0.0 and half_diag > 0.0001:
		var s_fit: float = fit_radius / half_diag
		if s_fit < s:
			s = s_fit
			capped = true
	# SQUASH: a flat surface whose content is a hex's worth of pieces — a field of crust plates, a spread
	# of gravel — cannot be made to read as ground by aiming its target height low, because one uniform
	# fit can be hex-filling OR low, never both. Aimed low, the pieces shrink into a clump in the middle
	# of the hex and read as debris; hex-filling, they are a pile across it. Squashing Y breaks that
	# trade: the footprint stays hex-filling (the width cap still sizes it) and the relief is flattened
	# into a sheet of crust. Only legitimate for a tile with `flat_normals`, since a non-uniform scale
	# skews true normals — and ground tiles are flat-normal by rule.
	var basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3(s, s * squash_y, s))
	# Map the model's ground-center (x/z center, GRADE plane) onto the origin: recenters the hex and
	# puts the surface on Y = 0, with everything below grade descending into the hex.
	#
	# `lift` raises the whole tile a hair. A depth tile carries its OWN ground plate, and the hex's
	# ground is drawn with its top face at exactly Y = 0 too — two coincident up-facing surfaces
	# z-fight, so the plate has to stand just above the ground it replaces.
	var pivot := Vector3(bounds.get_center().x, grade, bounds.get_center().z)
	var place: Vector3 = -(basis * pivot) + Vector3.UP * lift
	return {
		"xform": Transform3D(basis, place),
		"scale": s,
		"capped": capped,
		"grade": grade,
		"depth": depth_model * s,
		"lift": lift,
	}


## The PATCH fit: a uniform scale that sizes the model by an authored FOOTPRINT rather than clamping it
## into one hex, then the same recentre and grounding as [method fit_into_hex].
##
## Why this exists (`ROADMAP.md` §17): a hex is a RULES shape, and the display does not have to wear it.
## A tile fit into one hex can only ever be a hexagon with a building inside it — every object centred,
## every object inside the same circle, every object wearing its own baked pad. A patch asset is sized
## by its long side and its silhouette is free to cut across hex edges, which is what lets a district
## read as a place the hex grid is superimposed on.
##
## The scale comes from the model's UNROTATED footprint: `target_width` means "the long side of this
## block measures this many world units", and the placement's own yaw then turns it where it belongs.
## Measuring after the yaw would make `target_width` mean something different for every rotation.
##
## There is no width CAP here — that is the whole point — but a patch that comes out too tall to sit
## beside the district is warned about loudly rather than silently squashed, because the only honest fix
## is a different model.
static func fit_into_patch(
	parts: Array,
	target_width: float,
	yaw: float,
	grade_y: float = NAN,
	lift: float = 0.0
) -> Dictionary:
	var bounds: AABB = _bounds_of(parts)
	var grade: float = bounds.position.y if is_nan(grade_y) else grade_y
	var depth_model: float = maxf(grade - bounds.position.y, 0.0)
	var above: float = maxf(bounds.end.y - grade, 0.0001)
	var widest: float = maxf(maxf(bounds.size.x, bounds.size.z), 0.0001)
	var s: float = target_width / widest
	var height: float = above * s
	if height > PATCH_TALL_WARN:
		push_warning("AuthoredTileModels: a %s-wide patch comes out %.2f tall, past the %.2f a district tile reaches — expect it to tower over its neighbours." % [
			str(target_width), height, PATCH_TALL_WARN])
	var basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s))
	var pivot := Vector3(bounds.get_center().x, grade, bounds.get_center().z)
	var place: Vector3 = -(basis * pivot) + Vector3.UP * lift
	return {
		"xform": Transform3D(basis, place),
		"scale": s,
		"capped": false,
		"grade": grade,
		"depth": depth_model * s,
		"lift": lift,
	}


## Measures where a model's SURFACE plane is, for an author who has to declare `grade_y` but cannot see
## model-space coordinates: the widest horizontal slice. A tile's ground is its widest cross-section —
## a building widens at its base, a slab is widest at its top face — so the Y of the band with the
## largest horizontal reach is the plane that should sit on the hex floor. Logged with every tile so the
## number is read off the boot line instead of guessed. Returns the model's bottom when nothing is wider.
static func measure_grade_hint(parts: Array, bounds: AABB, bands: int = 24) -> float:
	if bounds.size.y <= 0.0001 or bands < 2:
		return bounds.position.y
	var reach: PackedFloat32Array = PackedFloat32Array()
	reach.resize(bands)
	for i in range(bands):
		reach[i] = 0.0
	var band_h: float = bounds.size.y / float(bands)
	for e: Dictionary in parts:
		var mi: MeshInstance3D = e["node"]
		if mi.mesh == null:
			continue
		var xform: Transform3D = e["xform"] as Transform3D
		for surf: int in range(mi.mesh.get_surface_count()):
			var arrays: Array = mi.mesh.surface_get_arrays(surf)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			for v: Vector3 in verts:
				var w: Vector3 = xform * v
				var idx: int = clampi(int((w.y - bounds.position.y) / band_h), 0, bands - 1)
				var r: float = sqrt(w.x * w.x + w.z * w.z)
				if r > reach[idx]:
					reach[idx] = r
	var best: int = 0
	for i in range(bands):
		if reach[i] > reach[best]:
			best = i
	return bounds.position.y + (float(best) + 0.5) * band_h


## Builds the tile's material from the registry's OWN texture paths. Keeping the albedo, normal and
## ORM beside the GLB in one entry means a re-taken model cannot leave a stale side file pointing at
## the previous take's textures — the drift a per-tile `.tres` invites.
static func _build_material(cfg: Dictionary, archetype_id: String) -> Material:
	var albedo_path: String = String(cfg.get("albedo", ""))
	if albedo_path.is_empty() or not ResourceLoader.exists(albedo_path):
		push_warning("AuthoredTileModels: '%s' has no albedo; using the model's own surface materials." % archetype_id)
		return null
	var mat := StandardMaterial3D.new()
	# ANISOTROPIC filtering, or every texture in the world is blurred along one axis. The camera is fixed
	# at ~35 degrees of pitch, so a tile's ground and every face of its building are heavily oblique — and
	# Godot's `rendering/textures/default_filters/anisotropic_filtering_level` does NOTHING unless the
	# material opts in with this filter (its own documentation says so, and nothing in this project set
	# it). This is what "the textures are soft" was, and it is why re-deriving these maps from 512 to 1024
	# changed nothing visible: the FILTER was the binding constraint, not the resolution.
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_texture = load(albedo_path) as Texture2D
	# Optional value trim. Needed because a `flat_normals` tile is fully lit by construction, so a
	# surface whose CONCEPT is dark wet asphalt (road, crosswalk) otherwise bounces pale and competes
	# with the buildings. The tint moves such a tile back to its own value without touching others.
	var tint: Color = cfg.get("albedo_tint", Color.WHITE)
	mat.albedo_color = tint
	# Vertex colours, for tiles whose own geometry has to carry its shading: a cavity's wall darkens
	# with depth and its water is a cold green, and none of that can come from a shared texture map.
	# Multiplied INTO the albedo map, so a mesh with no COLOR array (every GLB part) is unchanged.
	if bool(cfg.get("vertex_colors", false)):
		mat.vertex_color_use_as_albedo = true
	# A tile that wears one of the district's GROUND SURFACE maps has to sample it the way the GROUND
	# does, or the same texture appears at two different scales and the tile stops looking like ground:
	# the ground is triplanar in WORLD space, while an authored tile's UVs come from its own vertices —
	# a GLB's span 0..1 over the whole model, so the crack image stretched across a hex and read as a
	# pale blur. `world_uv` switches the tile to the ground's own projection, which also means the
	# district's crack network runs straight through a tile's relief instead of stopping at its edge.
	var uv_scale: float = float(cfg.get("uv_scale", 1.0))
	if bool(cfg.get("world_uv", false)):
		mat.uv1_triplanar = true
		# The property is `uv1_world_triplanar` — `triplanar_use_world_space` is a Godot 3 name, and
		# assigning it fails at RUNTIME with only a remap warning (the whole feature silently off).
		mat.uv1_world_triplanar = true
		# ALL THREE components, matching TerrainView's ground exactly. An up-facing triplanar surface
		# samples with the x/z components, so a z of 1.0 (which a naive Vector3(uv, uv, 1) gives) smears
		# the district's texture along one world axis — measured as the relief patches reading +10..+15
		# warm (R-B) against the pan's -1, because a smeared crack network averages its dark warm cracks
		# into every texel. Nothing here may be "close enough": same projection, same scale, same response.
		mat.uv1_scale = Vector3.ONE * uv_scale
		mat.roughness = 0.88
	elif not is_equal_approx(uv_scale, 1.0):
		mat.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	var normal_path: String = String(cfg.get("normal", ""))
	if not normal_path.is_empty() and ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path) as Texture2D
		mat.normal_scale = 1.0
	var orm_path: String = String(cfg.get("orm", ""))
	if not orm_path.is_empty() and ResourceLoader.exists(orm_path):
		mat.roughness_texture = load(orm_path) as Texture2D
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	# main.tscn has no reflection source: a metallic surface renders black.
	mat.metallic = 0.0
	mat.roughness = 1.0
	return mat


## Bakes [param norm] into every mesh instance's vertices/normals/tangents, producing one normalized
## [ArrayMesh] (one surface per source surface) ready for the MultiMesh path. A null [param material]
## keeps each surface's OWN material (the Sanctum's single baked albedo), which is what a one-off
## landmark wants; the tile registry passes a rebuilt material instead.
static func bake_parts(parts: Array, norm: Transform3D, material: Material, flat_normals: bool = false) -> ArrayMesh:
	var out := ArrayMesh.new()
	var basis: Basis = norm.basis
	for e: Dictionary in parts:
		var mi: MeshInstance3D = e["node"]
		var src: Mesh = mi.mesh
		if src == null:
			continue
		var xform: Transform3D = norm * (e["xform"] as Transform3D)
		for si: int in range(src.get_surface_count()):
			var arrays: Array = src.surface_get_arrays(si)
			if arrays.is_empty() or not (arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array):
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for vi: int in range(verts.size()):
				verts[vi] = xform * verts[vi]
			arrays[Mesh.ARRAY_VERTEX] = verts
			if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for ni: int in range(normals.size()):
					normals[ni] = Vector3.UP if flat_normals else (basis * normals[ni]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = normals
			if arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
				var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
				for ti: int in range(0, tangents.size(), 4):
					var t := Vector3(tangents[ti], tangents[ti + 1], tangents[ti + 2])
					t = (basis * t).normalized()
					tangents[ti] = t.x
					tangents[ti + 1] = t.y
					tangents[ti + 2] = t.z
				arrays[Mesh.ARRAY_TANGENT] = tangents
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var surf: int = out.get_surface_count() - 1
			var use_mat: Material = material
			if use_mat == null:
				use_mat = src.surface_get_material(si)
			if use_mat != null:
				out.surface_set_material(surf, use_mat)
	return out


static func _walk(n: Node, xform: Transform3D, out: Array) -> void:
	# Compose transforms by hand: a node NOT in the tree reports an identity global_transform.
	var t: Transform3D = xform
	if n is Node3D:
		t = xform * (n as Node3D).transform
	if n is MeshInstance3D:
		out.append({"node": n, "xform": t})
	for c: Node in n.get_children():
		_walk(c, t, out)


static func _bounds_of(parts: Array) -> AABB:
	var aabb := AABB()
	var first := true
	for e: Dictionary in parts:
		var mi: MeshInstance3D = e["node"]
		if mi.mesh == null:
			continue
		var w: AABB = (e["xform"] as Transform3D) * mi.mesh.get_aabb()
		if first:
			aabb = w
			first = false
		else:
			aabb = aabb.merge(w)
	return aabb


static func _tri_count(mesh: ArrayMesh) -> int:
	var total := 0
	for si: int in range(mesh.get_surface_count()):
		var idx: PackedInt32Array = mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX]
		total += int(idx.size() / 3.0)
	return total
