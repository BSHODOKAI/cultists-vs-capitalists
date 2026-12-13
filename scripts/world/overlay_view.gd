## OverlayView
##
## Renders flat ground decals and thin emissive meshes just above Y = 0 for:
##   • Hovered hex highlight + translucent ghost tower mesh + reason tooltip label
##   • Range ring sized in hex distances (for hovered build preview or selected tower)
##   • Ghost path (dashed emissive ribbon for upcoming boss extension preview)
##   • Preview overlap sigils (drawn brightly) & persistent overlap sigils (drawn subtly)
##   • Reserved preview hexes
class_name OverlayView
extends Node3D

const _HexMath = preload("res://scripts/core/hex_math.gd")
const _HexGrid = preload("res://scripts/path/hex_grid.gd")
const _ObjectiveInstance = preload("res://scripts/objectives/objective_instance.gd")
const _Theme = preload("res://scripts/core/visual_theme_data.gd")
const _PlaceholderModels = preload("res://scripts/world/placeholder_models.gd")
const _PlaceholderIcons = preload("res://scripts/ui/placeholder_icons.gd")
const _TowerLibrary = preload("res://scripts/towers/tower_library.gd")
const _AuthoredObjectiveModels = preload("res://scripts/world/authored_objective_models.gd")

## ---- THE DROP ROUTE DECISION, ON THE MAP ------------------------------------
## Every surveyed route is drawn in its OWN HUE (VisualThemeData.fork_route_color) -- the same hue it
## carries on its card in the decision panel, on its Hold button and in the banner that announces it,
## so "Route B" is the pink road everywhere it appears. The hues are chosen to be free of the map's own
## vocabulary (crossroads GOLD, build zone GREEN, condemned RED), because a route drawn in a colour the
## field already uses reads as that thing. The route the drop will cut is drawn at full strength; the
## others are the same colour at lower alpha, because they are the same KIND of thing (a road you could
## take) and differ only in whether you took it.
const FORK_LABEL_HELD: String = "· HELD"
const FORK_LABEL_CURRENT: String = "· CURRENT"
## Alternative routes are the same hue at this alpha. Measured in-game: at 0.34 the road nobody had
## taken all but vanished over the dark districts, which put the player back to comparing one visible
## road against nothing -- the exact "which one is Route B?" the colours exist to answer.
const FORK_DIM_ALPHA: float = 0.62

@export var theme_data: VisualThemeData

var _hover_root: Node3D
var _hover_ring: MeshInstance3D
var _hover_ring_mat: StandardMaterial3D
var _ghost_base_pad: MeshInstance3D
var _ghost_base_pad_mat: StandardMaterial3D
var _ghost_tower_mesh: MeshInstance3D
var _ghost_tower_mat: StandardMaterial3D
var _reason_label: Label3D

var _range_multimesh: MultiMeshInstance3D
var _ghost_path_multimesh: MultiMeshInstance3D
var _unselected_fork_multimesh: MultiMeshInstance3D
var _condemned_tower_multimesh: MultiMeshInstance3D
var _fork_candidate_labels: Array[Label3D] = []
var _preview_overlap_multimesh: MultiMeshInstance3D
var _persistent_overlap_multimesh: MultiMeshInstance3D
var _objective_unclaimed_multimesh: MultiMeshInstance3D
var _objective_claimed_multimesh: MultiMeshInstance3D
var _objective_captured_multimesh: MultiMeshInstance3D
## Flat fills showing the ground a site's REGION AURA actually covers.
var _objective_aura_multimesh: MultiMeshInstance3D
## Floating icon marker layers, one per site KIND, created on demand. A site needs a readable
## identity and the kind is what carries it, so each kind gets its own silhouette.
var _icon_layers: Dictionary = {}
## Quad meshes backing the icon layers, kept so a layer redrawn later reuses its geometry.
var _icon_meshes: Dictionary = {}
## Signature of the last drawn objective layout, so the layers are only rebuilt when
## the objective set or its states actually change (refresh runs every frame).
var _objective_sig: String = ""
## Signature of the last drawn LANDMARK set: the state signature plus which site hexes a tower now
## stands on. Kept separate from [member _objective_sig] because a tower placed on a site hex changes
## what the landmark layer draws without changing any site's STATE.
var _objective_model_sig: String = ""
## Live landmark nodes, one per site that has an authored model for its district (never more than
## `ObjectiveBalanceData.max_sites`). A node, not a MultiMesh: sites are few, each carries its own
## material, and one-per-site is what lets a single hex be hidden when a tower takes it.
var _objective_model_nodes: Array[Node3D] = []
var _objective_model_root: Node3D
var _reserved_multimesh: MultiMeshInstance3D
var _build_zone_valid_multimesh: MultiMeshInstance3D
var _build_zone_invalid_multimesh: MultiMeshInstance3D
var _ambient_build_zone_multimesh: MultiMeshInstance3D

var _ring_mesh: ArrayMesh
var _thin_ring_mesh: ArrayMesh
## Flat hex prism reused for every objective aura fill.
var _aura_mesh: ArrayMesh
## Height a site icon floats at. Above HexMath.TOWER_MAX_HEIGHT (1.5), so a tower built on the
## site's own hex can never cover its own marker, and above the street furniture underneath.
const _ICON_Y = 2.30
## On-screen footprint of a site icon in world units: a little over half a hex, so it reads at
## the default camera distance without swallowing the board it marks.
const _ICON_WORLD_SIZE = 0.62
## Icons stay slightly translucent so they mark a site without hiding what is behind them.
const _ICON_ALPHA = 0.80
var _dash_mesh: BoxMesh
var _unshaded_alpha_mat: StandardMaterial3D
var _last_pgen: PathGenerator = null
var _last_build_tower: TowerData = null
var _last_tower_system: TowerSystem = null
var _last_range_center: Vector2i = Vector2i(-999999, -999999)
var _last_range_radius: int = -1
var _last_range_color: Color = Color(0, 0, 0, 0)
## True once prewarm_build_visuals() has drawn the build-mode visuals off-screen (idempotent).
var _build_visuals_prewarmed: bool = false
## The off-screen warm rig, freed a few frames after it has drawn (see prewarm_build_visuals()).
var _prewarm_viewport: SubViewport = null


func _ready() -> void:
	if theme_data == null:
		theme_data = load("res://data/visual_theme.tres") as VisualThemeData
	if theme_data == null:
		theme_data = _Theme.new()

	_ring_mesh = _HexMath.build_hex_ring_mesh(_HexMath.HEX_SIZE * 0.90, _HexMath.HEX_SIZE * 0.72)
	_thin_ring_mesh = _HexMath.build_hex_ring_mesh(_HexMath.HEX_SIZE * 0.91, _HexMath.HEX_SIZE * 0.83)
	# Very flat prism used as a ground fill for objective auras.
	_aura_mesh = _HexMath.build_hex_prism_mesh(_HexMath.HEX_SIZE * 0.93, 0.010)
	_dash_mesh = BoxMesh.new()
	_dash_mesh.size = Vector3(0.42, 0.04, 0.65)

	_unshaded_alpha_mat = StandardMaterial3D.new()
	_unshaded_alpha_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_unshaded_alpha_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_unshaded_alpha_mat.vertex_color_use_as_albedo = true
	_unshaded_alpha_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_build_hover_nodes()
	_build_multimesh_layers()
	var xray_mat := StandardMaterial3D.new()
	xray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	xray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	xray_mat.vertex_color_use_as_albedo = true
	xray_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	xray_mat.no_depth_test = true
	xray_mat.render_priority = 4
	_ghost_path_multimesh.material_override = xray_mat
	_unselected_fork_multimesh.material_override = xray_mat
	_condemned_tower_multimesh.material_override = xray_mat


func _build_hover_nodes() -> void:
	_hover_root = Node3D.new()
	_hover_root.name = "HoverCursor"
	_hover_root.visible = false
	add_child(_hover_root)

	_hover_ring = MeshInstance3D.new()
	_hover_ring.mesh = _HexMath.build_hex_ring_mesh(_HexMath.HEX_SIZE * 0.96, _HexMath.HEX_SIZE * 0.74)
	_hover_ring.position = Vector3(0.0, 0.04, 0.0)
	_hover_ring_mat = StandardMaterial3D.new()
	_hover_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hover_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hover_ring_mat.no_depth_test = true
	_hover_ring_mat.render_priority = 4
	_hover_ring_mat.albedo_color = theme_data.hover_neutral_color
	_hover_ring.material_override = _hover_ring_mat
	_hover_root.add_child(_hover_ring)

	_ghost_base_pad = MeshInstance3D.new()
	_ghost_base_pad.mesh = _HexMath.build_hex_prism_mesh(_HexMath.HEX_SIZE * 0.74, 0.03)
	_ghost_base_pad.position = Vector3(0.0, 0.025, 0.0)
	_ghost_base_pad_mat = StandardMaterial3D.new()
	_ghost_base_pad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_base_pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_base_pad_mat.no_depth_test = true
	_ghost_base_pad_mat.render_priority = 3
	_ghost_base_pad_mat.albedo_color = Color(0.20, 0.95, 0.45, 0.65)
	_ghost_base_pad.material_override = _ghost_base_pad_mat
	_ghost_base_pad.visible = false
	_hover_root.add_child(_ghost_base_pad)

	_ghost_tower_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.36
	cyl.bottom_radius = 0.48
	cyl.height = 0.95
	_ghost_tower_mesh.mesh = cyl
	_ghost_tower_mesh.position = Vector3.ZERO
	_ghost_tower_mat = StandardMaterial3D.new()
	_ghost_tower_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_tower_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_tower_mat.vertex_color_use_as_albedo = true
	_ghost_tower_mat.no_depth_test = true
	_ghost_tower_mat.render_priority = 5
	_ghost_tower_mat.albedo_color = Color(0.45, 1.0, 0.62, 0.92)
	_ghost_tower_mesh.material_override = _ghost_tower_mat
	_ghost_tower_mesh.visible = false
	_hover_root.add_child(_ghost_tower_mesh)

	_reason_label = Label3D.new()
	_reason_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_reason_label.font_size = 24
	_reason_label.pixel_size = 0.008
	_reason_label.position = Vector3(0.0, 1.35, 0.0)
	_reason_label.modulate = Color(1.0, 0.45, 0.45, 1.0)
	_reason_label.visible = false
	_hover_root.add_child(_reason_label)


func _build_multimesh_layers() -> void:
	_range_multimesh = _create_layer("RangeRingLayer")
	_ghost_path_multimesh = _create_layer("GhostPathLayer")
	_unselected_fork_multimesh = _create_layer("UnselectedForkLayer")
	_condemned_tower_multimesh = _create_layer("CondemnedTowerLayer")
	_preview_overlap_multimesh = _create_layer("PreviewOverlapLayer")
	_persistent_overlap_multimesh = _create_layer("PersistentOverlapLayer")
	_reserved_multimesh = _create_layer("ReservedHexLayer")
	_build_zone_valid_multimesh = _create_layer("BuildZoneValidLayer")
	_build_zone_invalid_multimesh = _create_layer("BuildZoneInvalidLayer")
	_ambient_build_zone_multimesh = _create_layer("AmbientBuildZoneLayer")
	_objective_unclaimed_multimesh = _create_layer("ObjectiveUnclaimedLayer")
	_objective_claimed_multimesh = _create_layer("ObjectiveClaimedLayer")
	_objective_captured_multimesh = _create_layer("ObjectiveCapturedLayer")
	# Aura fills sit UNDER the rings (y 0.030 vs 0.062+) so both stay readable.
	_objective_aura_multimesh = _create_layer("ObjectiveAuraLayer")
	# Site icon layers are deliberately NOT built here: one exists per site kind, so they are
	# minted on demand by _icon_layer_for with their own billboarded material.


func _create_layer(layer_name: String) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = layer_name
	mmi.material_override = _unshaded_alpha_mat
	add_child(mmi)
	return mmi


## Draws the build-mode visuals ONCE, in a tiny off-screen viewport, at load.
##
## The first arm of the ghost compiled its pipelines inside the frame the player pressed the hotkey
## (~59 ms measured, reported as "compiled shaders or pipelines"): the ghost pad, hover ring, ghost
## tower and validity rings are created HIDDEN and only ever drawn once the player builds, so their
## pipelines, meshes and textures were all first-use in that frame. This renders the exact same
## mesh + material + instancing combinations into a 64x64 SubViewport (same device; pipelines are
## process-wide) for a few frames and then frees the rig. Nothing it draws reaches the screen.
##
## Called from MainSceneController after the world is built, next to the tile/tower prewarms.
## [param pairs] are extra {mesh, material} draws to warm alongside the overlay's own (the authored
## towers' REAL mounted base/module pieces — the first PLACE of each tower is otherwise where their
## pipelines and texture uploads land).
func prewarm_build_visuals(pairs: Array = []) -> void:
	if _build_visuals_prewarmed:
		return
	_build_visuals_prewarmed = true
	if DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.name = "BuildVisualPrewarm"
	vp.size = Vector2i(64, 64)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 8.0, 0.001)
	cam.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	vp.add_child(cam)

	var holder := Node3D.new()
	# Single-draw combos: the ghost pad, the hover ring, and every tower's ghost mesh (an authored
	# tower's ghost is its real T1 base -- the bake that used to land inside the select frame).
	var singles: Array[Mesh] = [_ghost_base_pad.mesh, _hover_ring.mesh]
	var single_mats: Array[Material] = [_ghost_base_pad_mat, _hover_ring_mat]
	for t: TowerData in _TowerLibrary.load_towers():
		if t == null:
			continue
		var ghost_mesh: ArrayMesh = _PlaceholderModels.get_tower_ghost_mesh(t.id)
		if ghost_mesh != null:
			singles.append(ghost_mesh)
			single_mats.append(_ghost_tower_mat)
	for p: Variant in pairs:
		var pd: Dictionary = p as Dictionary
		var pair_mesh: Mesh = pd.get("mesh") as Mesh
		var pair_mat: Material = pd.get("material") as Material
		if pair_mesh != null and pair_mat != null:
			singles.append(pair_mesh)
			single_mats.append(pair_mat)
	for i in range(singles.size()):
		var mesh_i: Mesh = singles[i]
		if mesh_i == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh_i
		mi.material_override = single_mats[i]
		# Laid out in rows of eight in world-space; the top-down camera at y=8 covers ~9 units, so
		# every instance draws at least one pixel. (A culled instance would warm nothing.)
		mi.position = Vector3(float(i % 8) - 3.5, 0.0, float(i) / 8.0 - 2.5)
		holder.add_child(mi)
	# MultiMesh combos: every overlay layer draws the same material, so warm each distinct mesh.
	for mesh_v: Mesh in [_ring_mesh, _thin_ring_mesh, _aura_mesh, _dash_mesh]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh_v
		mm.instance_count = 1
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _unshaded_alpha_mat
		holder.add_child(mmi)
	# The rejection tooltip is a Label3D with the same shape as the real one.
	var probe := Label3D.new()
	probe.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	probe.font_size = _reason_label.font_size
	probe.pixel_size = _reason_label.pixel_size
	probe.text = "blocked"
	holder.add_child(probe)
	vp.add_child(holder)
	add_child(vp)
	_prewarm_viewport = vp
	# A few rendered frames are all it takes; the pipelines persist for the process.
	for _i in range(3):
		await get_tree().process_frame
	if is_instance_valid(_prewarm_viewport):
		_prewarm_viewport.queue_free()
	_prewarm_viewport = null


## Updates hover highlight, ghost tower mesh, range ring, and rejection reason tooltip.
func update_hover(
	hex: Vector2i,
	has_hover: bool,
	build_tower: TowerData,
	validation: Dictionary,
	selected_tower: TowerInstance,
	tower_system: TowerSystem
) -> void:
	if _last_build_tower != build_tower or _last_tower_system != tower_system:
		_last_build_tower = build_tower
		_last_tower_system = tower_system
		if _last_pgen != null:
			_refresh_build_zone_highlights(_last_pgen, build_tower, tower_system)

	if not has_hover:
		_hover_root.visible = false
		_update_range_ring(selected_tower, null, Vector2i.ZERO, false, tower_system)
		return

	_hover_root.visible = true
	_hover_root.global_position = _HexMath.hex_to_world(hex, 0.0)

	if build_tower != null:
		var valid: bool = bool(validation.get("ok", false))
		var reason: String = String(validation.get("reason", ""))
		var ring_col: Color = Color(0.20, 1.0, 0.48, 0.96) if valid else Color(1.0, 0.22, 0.25, 0.96)
		var ghost_col: Color = Color(0.55, 1.0, 0.68, 0.92) if valid else Color(1.0, 0.32, 0.32, 0.90)
		var pad_col: Color = Color(0.15, 0.88, 0.40, 0.58) if valid else Color(0.92, 0.18, 0.20, 0.58)
		_hover_ring_mat.albedo_color = ring_col
		_ghost_base_pad_mat.albedo_color = pad_col
		_ghost_base_pad.visible = true
		_ghost_tower_mesh.mesh = _PlaceholderModels.get_tower_ghost_mesh(build_tower.id)
		_ghost_tower_mat.albedo_color = ghost_col
		_ghost_tower_mesh.visible = true
		if not valid and not reason.is_empty():
			_reason_label.text = _format_rejection_reason(reason)
			_reason_label.visible = true
		else:
			_reason_label.visible = false
		_update_range_ring(null, build_tower, hex, true, tower_system)
	else:
		_hover_ring_mat.albedo_color = theme_data.hover_neutral_color
		_ghost_base_pad.visible = false
		_ghost_tower_mesh.visible = false
		_reason_label.visible = false
		_update_range_ring(selected_tower, null, hex, false, tower_system)


func _format_rejection_reason(reason: String) -> String:
	match reason:
		"path_hex":
			return "Cannot build on Path"
		"blocked_hex":
			return "Blocked Terrain (Rubble)"
		"reserved_hex":
			return "Reserved by Path Preview"
		"occupied_hex":
			return "Hex Occupied"
		"out_of_build_range":
			return "Too Far from Path (>2 Hexes)"
		"not_adjacent_to_path":
			return "Must Build Adjacent to Path (1 Hex)"
		"insufficient_offerings":
			return "Insufficient Offerings"
		"insufficient_scrap":
			return "Insufficient Scrap"
		_:
			return reason.capitalize()


static func is_buff_tower_def(td: TowerData, inst: TowerInstance = null) -> bool:
	if inst != null and inst.has_behavior("chop_shop"):
		return true
	if td == null:
		return false
	if td.targeting_mode == TowerData.TargetingMode.BUFF_SHRINE:
		return true
	return false


func get_active_range_ring_color(selected_tower: TowerInstance, build_tower: TowerData, in_build_mode: bool) -> Color:
	var td: TowerData = build_tower if in_build_mode else (selected_tower.def if selected_tower != null else null)
	var inst: TowerInstance = null if in_build_mode else selected_tower
	if is_buff_tower_def(td, inst):
		return theme_data.buff_range_ring_color
	return theme_data.range_ring_color


func _update_range_ring(
	selected_tower: TowerInstance,
	build_tower: TowerData,
	hover_hex: Vector2i,
	in_build_mode: bool,
	tower_system: TowerSystem
) -> void:
	var center_hex: Vector2i = Vector2i.ZERO
	var radius_hexes: int = 0

	if in_build_mode and build_tower != null:
		center_hex = hover_hex
		radius_hexes = build_tower.range_hexes if build_tower.range_hexes > 0 else build_tower.aura_radius_hexes
	elif selected_tower != null and tower_system != null:
		center_hex = selected_tower.hex
		radius_hexes = tower_system.get_effective_tower_range_hexes(selected_tower)
		if radius_hexes <= 0 and selected_tower.has_behavior("chop_shop"):
			radius_hexes = int(selected_tower.get_behavior_param("chop_shop", "radius_hexes", 3))

	if radius_hexes <= 0:
		if _last_range_radius != 0:
			_last_range_radius = 0
			_range_multimesh.multimesh = null
		return

	var ring_col: Color = get_active_range_ring_color(selected_tower, build_tower, in_build_mode)
	if (
		_range_multimesh.multimesh != null
		and center_hex == _last_range_center
		and radius_hexes == _last_range_radius
		and ring_col == _last_range_color
	):
		return
	_last_range_center = center_hex
	_last_range_radius = radius_hexes
	_last_range_color = ring_col
	var ring_hexes: Array[Vector2i] = _HexMath.disk(center_hex, radius_hexes)
	_populate_ring_multimesh(_range_multimesh, ring_hexes, ring_col, 0.05)


## Refreshes persistent overlap sigils, preview overlap sigils, ghost path ribbon, and reserved hexes.
func refresh_path_overlays(pgen: PathGenerator) -> void:
	if pgen == null:
		return
	_last_pgen = pgen
	_refresh_build_zone_highlights(pgen, _last_build_tower, _last_tower_system)

	# 1. Persistent overlap hexes (subtle chalk sigils)
	_populate_ring_multimesh(
		_persistent_overlap_multimesh,
		pgen.persistent_overlap_hexes,
		theme_data.persistent_overlap_color,
		0.03
	)

	# 2. Preview overlap hexes (bright gold sigils)
	_populate_ring_multimesh(
		_preview_overlap_multimesh,
		pgen.preview_overlap_hexes,
		theme_data.preview_overlap_color,
		0.045
	)

	# 3. Reserved hexes
	var reserved: Array[Vector2i] = pgen.grid.get_reserved_hexes() if pgen.grid != null else []
	_populate_ring_multimesh(
		_reserved_multimesh,
		reserved,
		theme_data.reserved_hex_color,
		0.025
	)

	# 3b. Objective sites (unclaimed / claimed / captured)
	_refresh_objective_overlays()

	# 4. Ghost path dashed emissive ribbon
	if pgen.ghost_path_hexes.is_empty():
		_ghost_path_multimesh.multimesh = null
	else:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _dash_mesh
		mm.instance_count = pgen.ghost_path_hexes.size()
		for i in range(pgen.ghost_path_hexes.size()):
			var gh: Vector2i = pgen.ghost_path_hexes[i]
			var wp: Vector3 = _HexMath.hex_to_world(gh, 0.08)
			var prev_h: Vector2i = pgen.path_hexes[pgen.path_hexes.size() - 1] if i == 0 and not pgen.path_hexes.is_empty() else (pgen.ghost_path_hexes[i - 1] if i > 0 else gh)
			if pgen.preview_is_fork and i == 0 and pgen.selected_fork_candidate_index < pgen.fork_candidates.size():
				var sel_cand: Dictionary = pgen.fork_candidates[pgen.selected_fork_candidate_index]
				var j_idx: int = clampi(int(sel_cand.get("join_index", 0)), 0, maxi(0, pgen.path_hexes.size() - 1))
				if not pgen.path_hexes.is_empty():
					prev_h = pgen.path_hexes[j_idx]
			var prev_wp: Vector3 = _HexMath.hex_to_world(prev_h, 0.08)
			var dir: Vector3 = wp - prev_wp
			var dash_basis := Basis.IDENTITY
			if dir.length_squared() > 0.001:
				dash_basis = Basis.looking_at(dir.normalized(), Vector3.UP)
			mm.set_instance_transform(i, Transform3D(dash_basis, wp))
			var sel_col: Color = (
				fork_ribbon_color(pgen.selected_fork_candidate_index, pgen.selected_fork_candidate_index)
				if pgen.preview_is_fork else theme_data.ghost_path_color
			)
			mm.set_instance_color(i, sel_col)
		_ghost_path_multimesh.multimesh = mm

	# 5. Unselected fork candidate ribbons, condemned tower hazard rings, and route labels
	_refresh_fork_candidate_overlays(pgen)


func _refresh_fork_candidate_overlays(pgen: PathGenerator) -> void:
	for lbl: Label3D in _fork_candidate_labels:
		if is_instance_valid(lbl):
			lbl.visible = false

	if pgen == null or not pgen.preview_is_fork or pgen.fork_candidates.is_empty():
		if _unselected_fork_multimesh != null:
			_unselected_fork_multimesh.multimesh = null
		if _condemned_tower_multimesh != null:
			_condemned_tower_multimesh.multimesh = null
		return

	# Once a route is HELD the question is answered and the alternatives are no longer options, so they
	# stop being drawn: the field keeps the held route (where the drop lands) and its crushed-tower
	# rings, and nothing else. While the question is open every surveyed route is drawn in ITS OWN
	# colour -- the colour its card and its Hold button carry in the decision panel.
	var route_held: bool = _fork_route_is_held()

	# Condemned tower hazard rings on the currently selected candidate route
	var condemned: Array[Vector2i] = pgen.get_condemned_tower_hexes()
	_populate_ring_multimesh(
		_condemned_tower_multimesh,
		condemned,
		Color(1.0, 0.16, 0.16, 0.96),
		0.088
	)

	# Unselected fork candidate ribbons
	var unsel_transforms: Array[Transform3D] = []
	var unsel_colors: Array[Color] = []

	for c_idx in range(pgen.fork_candidates.size()):
		var cand: Dictionary = pgen.fork_candidates[c_idx]
		var nh: Array[Vector2i] = cand.get("new_hexes", []) as Array[Vector2i]
		if nh.is_empty():
			continue

		var is_sel: bool = (c_idx == pgen.selected_fork_candidate_index)
		if route_held and not is_sel:
			continue

		# Spawn/End label for each candidate
		while _fork_candidate_labels.size() <= c_idx:
			var nl := Label3D.new()
			nl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			# Quieter than the old 26 px billboards: the routes run across the whole map, and a label
			# that shouts is a label that covers the ground the player is trying to read.
			nl.font_size = 20
			nl.pixel_size = 0.0075
			nl.no_depth_test = true
			nl.render_priority = 6
			add_child(nl)
			_fork_candidate_labels.append(nl)

		var lbl_node: Label3D = _fork_candidate_labels[c_idx]
		# The route's name, in the route's own colour, is the whole label: a route is identified by its
		# colour and its name, and the counts live on the card that also offers the actions.
		var c_label: String = String(cand.get("label", "Route %d" % (c_idx + 1)))
		var state_str: String = ""
		if is_sel:
			state_str = "  %s" % (FORK_LABEL_HELD if route_held else FORK_LABEL_CURRENT)
		lbl_node.text = "%s%s" % [c_label.to_upper(), state_str]
		lbl_node.modulate = _fork_route_color(c_idx)
		lbl_node.global_position = _HexMath.hex_to_world(nh[nh.size() - 1], 1.65)
		lbl_node.visible = true

		if is_sel:
			continue

		var j_idx: int = clampi(int(cand.get("join_index", 0)), 0, maxi(0, pgen.path_hexes.size() - 1))
		var col: Color = fork_ribbon_color(c_idx, pgen.selected_fork_candidate_index)
		for i in range(nh.size()):
			var gh: Vector2i = nh[i]
			var wp: Vector3 = _HexMath.hex_to_world(gh, 0.068)
			var prev_h: Vector2i = pgen.path_hexes[j_idx] if (i == 0 and not pgen.path_hexes.is_empty()) else (nh[i - 1] if i > 0 else gh)
			var prev_wp: Vector3 = _HexMath.hex_to_world(prev_h, 0.068)
			var dir: Vector3 = wp - prev_wp
			var dash_basis := Basis.IDENTITY
			if dir.length_squared() > 0.001:
				dash_basis = Basis.looking_at(dir.normalized(), Vector3.UP)
			unsel_transforms.append(Transform3D(dash_basis, wp))
			unsel_colors.append(col)

	if unsel_transforms.is_empty():
		_unselected_fork_multimesh.multimesh = null
	else:
		var u_mm := MultiMesh.new()
		u_mm.transform_format = MultiMesh.TRANSFORM_3D
		u_mm.use_colors = true
		u_mm.mesh = _dash_mesh
		u_mm.instance_count = unsel_transforms.size()
		for i in range(unsel_transforms.size()):
			u_mm.set_instance_transform(i, unsel_transforms[i])
			u_mm.set_instance_color(i, unsel_colors[i])
		_unselected_fork_multimesh.multimesh = u_mm


## True when the run holds a drop route: the fork question is answered, so the map stops advertising
## the routes nobody took. Read from the run state rather than passed in, so every refresh path (a
## hover, a rebuild, a preview) agrees; a null GameState (headless geometry tests) means "not held".
func _fork_route_is_held() -> bool:
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		return false
	return bool(gs.call("is_fork_route_confirmed"))


## The hue a surveyed route is drawn in, from the SHARED palette the decision panel and the alert
## banner read too -- so the pink ribbon on the map is the pink "Route B" card and the pink "ROUTE B
## HELD" banner. One source, no way for the three to disagree.
func _fork_route_color(route_index: int) -> Color:
	if theme_data != null:
		return VisualThemeData.fork_route_color(route_index)
	return _Theme.fork_route_color(route_index)


## The colour a surveyed route's RIBBON is drawn in: the route's own hue at full strength when it is
## the route the drop holds, the same hue dimmed when it is not. Never a different colour (the old
## grey-everything-else made "Route A vs Route B" unreadable) and never a shared colour (then the two
## roads looked like one). Used by the drawing code and by the tests, so the rule has one home.
func fork_ribbon_color(route_index: int, selected_index: int) -> Color:
	var hue: Color = _fork_route_color(route_index)
	if route_index == selected_index:
		return hue
	return _Theme.fork_route_dim(hue, FORK_DIM_ALPHA)


func _populate_ring_multimesh(target: MultiMeshInstance3D, hexes: Array[Vector2i], color: Color, y_offset: float, custom_mesh: ArrayMesh = null) -> void:
	if target == null:
		return
	if hexes.is_empty():
		target.multimesh = null
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = custom_mesh if custom_mesh != null else _ring_mesh
	mm.instance_count = hexes.size()
	for i in range(hexes.size()):
		var wp: Vector3 = _HexMath.hex_to_world(hexes[i], y_offset)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, wp))
		mm.set_instance_color(i, color)
	target.multimesh = mm


func _refresh_build_zone_highlights(pgen: PathGenerator, build_tower: TowerData, tower_system: TowerSystem) -> void:
	if pgen == null or pgen.grid == null:
		return
	var valid_hexes: Array[Vector2i] = []
	var invalid_hexes: Array[Vector2i] = []
	var needs_adjacent: bool = (build_tower != null and build_tower.id == "the_congregation")

	for h: Vector2i in pgen._build_zone_map.keys():
		if pgen._path_index_map.has(h) or pgen.grid.is_path_hex(h):
			continue
		var can_build_here: bool = pgen.can_place_tower(h)
		if can_build_here and needs_adjacent and tower_system != null and not tower_system.is_adjacent_to_path(h):
			can_build_here = false
		if can_build_here:
			valid_hexes.append(h)
		else:
			invalid_hexes.append(h)

	if build_tower != null:
		_ambient_build_zone_multimesh.multimesh = null
		_populate_ring_multimesh(_build_zone_valid_multimesh, valid_hexes, theme_data.build_zone_valid_color, 0.022)
		_populate_ring_multimesh(_build_zone_invalid_multimesh, invalid_hexes, theme_data.build_zone_invalid_color, 0.020, _thin_ring_mesh)
	else:
		_build_zone_valid_multimesh.multimesh = null
		_build_zone_invalid_multimesh.multimesh = null
		# NO per-hex ambient border. It drew "may build" one hex at a time — the grid's own read — and
		# the ambient cue is the GROUND's ribbon now (the continuous surface's build cue, §19 item 2:
		# a smooth corridor around the lane). The exact per-hex answer is still here the moment a
		# palette opens, which is the cue that has to be precise.
		_ambient_build_zone_multimesh.multimesh = null


## Draws Objective sites in three distinct rings: unclaimed (pale), claimed by the
## cult (green) and corporate-captured (red). Rebuilt only when the objective set or
## its states change, because refresh_path_overlays runs every frame.
func _refresh_objective_overlays() -> void:
	var gs: Node = get_node_or_null("/root/GameState")
	var obj: ObjectiveSystem = null
	if gs != null and gs.get("objective_system") != null:
		obj = gs.get("objective_system") as ObjectiveSystem
	if obj == null:
		if not _objective_sig.is_empty():
			_objective_sig = ""
			_objective_model_sig = ""
			_objective_unclaimed_multimesh.multimesh = null
			_objective_claimed_multimesh.multimesh = null
			_objective_captured_multimesh.multimesh = null
			_objective_aura_multimesh.multimesh = null
			_clear_objective_icon_layers()
			_clear_objective_model_nodes()
		return

	# Two gates, because the layers change for different reasons: the site set and its states rebuild the
	# rings, fills and glyphs, while a TOWER built on a site hex changes only the LANDMARK layer — the hex
	# is a tower now, so the prop goes. Both keys are computed every frame (a handful of dictionary hits);
	# the work behind them still runs only when something moved.
	var sig: String = obj.get_state_signature()
	var model_sig: String = sig + "|" + _objective_model_occupancy_key(obj)
	if sig == _objective_sig and model_sig == _objective_model_sig:
		return
	if sig != _objective_sig:
		_objective_sig = sig
		_populate_ring_multimesh(
			_objective_unclaimed_multimesh,
			obj.get_state_hexes(_ObjectiveInstance.State.UNCLAIMED),
			theme_data.objective_unclaimed_color,
			0.062
		)
		_populate_ring_multimesh(
			_objective_claimed_multimesh,
			obj.get_state_hexes(_ObjectiveInstance.State.CLAIMED),
			theme_data.objective_claimed_color,
			0.070
		)
		_populate_ring_multimesh(
			_objective_captured_multimesh,
			obj.get_state_hexes(_ObjectiveInstance.State.CAPTURED),
			theme_data.objective_captured_color,
			0.078
		)

	# Region fills: show the ground the effects actually REACH. A ring says "something is
	# here"; only the fill says which hexes a site affects -- and that is the whole point of
	# auras being local.
	#
	# Unclaimed sites get a fill too, deliberately dimmer. They used to be ring-only, on the
	# theory that a site with no effect should not add noise -- but an unclaimed site is the
	# one a player most needs to FIND, and a thin pale ring over dark district art proved to
	# be effectively invisible. Dim beats absent.
	_populate_objective_aura_multimesh(
		obj.get_state_hexes(_ObjectiveInstance.State.UNCLAIMED),
		obj.get_state_hexes(_ObjectiveInstance.State.CLAIMED),
		obj.get_state_hexes(_ObjectiveInstance.State.CAPTURED),
		obj.get_aura_radius()
	)
	_populate_objective_icons(obj)

	if model_sig != _objective_model_sig:
		_objective_model_sig = model_sig
		_populate_objective_models(obj)


## Which site hexes a tower now stands on, as a compact string for the landmark layer's gate. Sites are
## few (`ObjectiveBalanceData.max_sites`), so this is a handful of dictionary hits per frame.
func _objective_model_occupancy_key(obj: ObjectiveSystem) -> String:
	var grid: HexGrid = null
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null:
		grid = gs.get("hex_grid") as HexGrid
	if grid == null:
		return ""
	var bits: String = ""
	for inst: ObjectiveInstance in obj.objectives:
		bits += "1" if grid.is_tower_occupied(inst.hex) else "0"
	return bits


## Draws each site's LANDMARK: the district's own model of that site kind, on the site's hex.
##
## Resolved from the SITE HEX's district (its identity biome), never from the seam's borrowed display
## biome: a site on a boundary must look like the ground it stands on. A district with no authored
## landmark for that kind draws nothing here and keeps the floating glyph, which is the shipped marker
## and still says the state.
##
## A hex a tower has taken draws no landmark either — the hex IS a tower, and the prop's whole premise is
## that it is ground furniture the player replaces. The ring, the fill and the glyph are unaffected.
func _populate_objective_models(obj: ObjectiveSystem) -> void:
	_clear_objective_model_nodes()

	var gs: Node = get_node_or_null("/root/GameState")
	var district_map: DistrictMap = null
	var grid: HexGrid = null
	if gs != null:
		district_map = gs.get("district_map") as DistrictMap
		grid = gs.get("hex_grid") as HexGrid

	for inst: ObjectiveInstance in obj.objectives:
		var kind: String = "" if inst.data == null else inst.data.id
		if kind.is_empty():
			continue
		if grid != null and grid.is_tower_occupied(inst.hex):
			continue
		var biome_id: String = ""
		if district_map != null:
			var biome: BiomeData = district_map.biome_at(inst.hex)
			if biome != null:
				biome_id = biome.id
		if biome_id.is_empty():
			continue
		var entry: Dictionary = _AuthoredObjectiveModels.get_entry(kind, biome_id)
		if entry.is_empty():
			continue
		var mesh: Mesh = entry.get("mesh") as Mesh
		if mesh == null:
			continue
		var node := MeshInstance3D.new()
		node.name = "ObjectiveModel_%s_%d_%d" % [kind, inst.hex.x, inst.hex.y]
		node.mesh = mesh
		var mat: Material = entry.get("material") as Material
		if mat != null:
			node.material_override = mat
		node.position = _HexMath.hex_to_world(inst.hex, 0.0)
		_ensure_objective_model_root().add_child(node)
		_objective_model_nodes.append(node)


func _ensure_objective_model_root() -> Node3D:
	if _objective_model_root == null or not is_instance_valid(_objective_model_root):
		_objective_model_root = Node3D.new()
		_objective_model_root.name = "ObjectiveModels"
		add_child(_objective_model_root)
	return _objective_model_root


func _clear_objective_model_nodes() -> void:
	for node: Node3D in _objective_model_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_objective_model_nodes.clear()


## Draws every hex inside a site's aura as a faint flat fill, tinted by state. Groups are laid
## down strongest-signal-first, so where auras overlap a hex shows the state that needs action:
## a captured site is buffing the enemy right now, so its red beats the cult's green, which in
## turn beats a merely unclaimed marker.
func _populate_objective_aura_multimesh(
	unclaimed: Array[Vector2i],
	claimed: Array[Vector2i],
	captured: Array[Vector2i],
	radius: int
) -> void:
	var target: MultiMeshInstance3D = _objective_aura_multimesh
	if target == null:
		return
	if radius <= 0 or (unclaimed.is_empty() and claimed.is_empty() and captured.is_empty()):
		target.multimesh = null
		return

	var seen: Dictionary = {}
	var hexes: Array[Vector2i] = []
	var colors: Array[Color] = []
	var groups: Array = [
		[captured, theme_data.objective_captured_color, 0.34],
		[claimed, theme_data.objective_claimed_color, 0.30],
		[unclaimed, theme_data.objective_unclaimed_color, 0.20],
	]
	for grp: Array in groups:
		var centers: Array[Vector2i] = grp[0] as Array[Vector2i]
		var base_col: Color = grp[1] as Color
		var alpha: float = grp[2] as float
		var aura_col := Color(base_col.r, base_col.g, base_col.b, alpha)
		for c: Vector2i in centers:
			# Walk a disk sized by the ACTUAL radius, not a hardcoded 2-hex helper:
			# otherwise raising aura_radius_hexes would render a short aura while the
			# effect quietly reached further.
			for dq in range(-radius, radius + 1):
				for dr in range(-radius, radius + 1):
					var off := Vector2i(dq, dr)
					if _HexGrid.hex_distance(Vector2i.ZERO, off) > radius:
						continue
					var h: Vector2i = c + off
					if seen.has(h):
						continue
					seen[h] = true
					hexes.append(h)
					colors.append(aura_col)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _aura_mesh
	mm.instance_count = hexes.size()
	for i in range(hexes.size()):
		mm.set_instance_transform(
			i, Transform3D(Basis.IDENTITY, _HexMath.hex_to_world(hexes[i], 0.030))
		)
		mm.set_instance_color(i, colors[i])
	target.multimesh = mm


## Floats a glyph above each site, coloured by state. The ring bounds a site's ground and the
## fill shows its reach, but neither can say WHICH site it is -- and both sit under whatever
## gets built on the hex. An icon hovering above the tile stays readable over terrain, towers
## and street furniture, and its silhouette is what carries the kind.
func _populate_objective_icons(obj: ObjectiveSystem) -> void:
	# Group by kind: a MultiMesh draws exactly one mesh, and the whole point is that the kinds
	# do NOT share a silhouette.
	var by_kind: Dictionary = {}
	for inst: ObjectiveInstance in obj.objectives:
		var kind: String = "" if inst.data == null else inst.data.id
		if not by_kind.has(kind):
			by_kind[kind] = []
		var bucket: Array = by_kind[kind]
		bucket.append(inst)

	# A kind with no sites left must not leave a stale icon hovering over the board.
	for kind: String in _icon_layers.keys():
		if not by_kind.has(kind):
			(_icon_layers[kind] as MultiMeshInstance3D).multimesh = null

	for kind: String in by_kind.keys():
		var sites: Array = by_kind[kind]
		var layer: MultiMeshInstance3D = _icon_layer_for(kind)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _icon_meshes[kind] as Mesh
		mm.instance_count = sites.size()
		for i in range(sites.size()):
			var inst: ObjectiveInstance = sites[i]
			mm.set_instance_transform(
				i, Transform3D(Basis.IDENTITY, _HexMath.hex_to_world(inst.hex, _ICON_Y))
			)
			var col: Color = _objective_state_color(inst.state)
			mm.set_instance_color(i, Color(col.r, col.g, col.b, _ICON_ALPHA))
		layer.multimesh = mm


func _clear_objective_icon_layers() -> void:
	for kind: String in _icon_layers.keys():
		(_icon_layers[kind] as MultiMeshInstance3D).multimesh = null


## Builds (once) the billboarded icon layer for [param kind]. The material is deliberately not
## the shared unshaded decal material: an icon has to face the camera and carries its own glyph
## texture, so it cannot be a ground-decal override.
func _icon_layer_for(kind: String) -> MultiMeshInstance3D:
	if _icon_layers.has(kind):
		return _icon_layers[kind] as MultiMeshInstance3D

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _PlaceholderIcons.objective_icon(kind)
	# Draw over the city: a marker that can be hidden behind a skyscraper is not a marker.
	# Opacity is what keeps it from blocking the board, not occlusion.
	mat.no_depth_test = true
	mat.render_priority = 5

	var quad := QuadMesh.new()
	quad.size = Vector2(_ICON_WORLD_SIZE, _ICON_WORLD_SIZE)
	quad.material = mat

	var layer := MultiMeshInstance3D.new()
	layer.name = "ObjectiveIconLayer_%s" % kind
	# NOTE: MultiMeshInstance3D has no `mesh` property of its own -- geometry and material come
	# from the MultiMesh's mesh, which is why the quad is stored and handed to it on populate.
	add_child(layer)
	_icon_meshes[kind] = quad
	_icon_layers[kind] = layer
	return layer


## Maps an objective state to its theme colour, so the ring, fill and marker layers cannot
## drift apart.
func _objective_state_color(state: int) -> Color:
	match state:
		_ObjectiveInstance.State.CLAIMED:
			return theme_data.objective_claimed_color
		_ObjectiveInstance.State.CAPTURED:
			return theme_data.objective_captured_color
		_:
			return theme_data.objective_unclaimed_color
