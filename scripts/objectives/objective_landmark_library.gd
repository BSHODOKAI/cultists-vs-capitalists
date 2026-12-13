## ObjectiveLandmarkLibrary
##
## Loads the [ObjectiveLandmarkData] records from res://data/objective_landmarks/ -- one per
## (kind, district) pair a run can settle a site on: 3 kinds x however many districts
## [BiomeLibrary] ships.
##
## A MISS is not an error at runtime: a site in a district with no record keeps the generic kind
## name from [ObjectiveData], so a new district renders a named site (a plain one) rather than an
## anonymous or crashing one. The pair coverage test is what makes a miss visible, by requiring a
## record for every pair the district resolver can actually produce.
class_name ObjectiveLandmarkLibrary
extends RefCounted

const LANDMARKS_DIR: String = "res://data/objective_landmarks"

static var _records: Array[ObjectiveLandmarkData] = []
static var _by_key: Dictionary = {}
static var _loaded: bool = false


## Loads every .tres in LANDMARKS_DIR, sorted by filename so the set is deterministic across
## platforms. Cached after the first call.
static func load_all() -> Array[ObjectiveLandmarkData]:
	if _loaded:
		return _records
	_loaded = true
	if not DirAccess.dir_exists_absolute(LANDMARKS_DIR):
		return _records
	var names: Array[String] = []
	var dir: DirAccess = DirAccess.open(LANDMARKS_DIR)
	if dir == null:
		return _records
	dir.list_dir_begin()
	var f: String = dir.get_next()
	while not f.is_empty():
		if not dir.current_is_dir() and f.ends_with(".tres"):
			names.append(f)
		f = dir.get_next()
	dir.list_dir_end()
	names.sort()
	for n: String in names:
		var rec := load("%s/%s" % [LANDMARKS_DIR, n]) as ObjectiveLandmarkData
		if rec == null:
			push_error("ObjectiveLandmarkLibrary: %s is not an ObjectiveLandmarkData" % n)
			continue
		_records.append(rec)
		var key: String = ObjectiveLandmarkData.make_key(rec.kind_id, rec.biome_id)
		if _by_key.has(key):
			push_error("ObjectiveLandmarkLibrary: duplicate record for %s (%s)" % [key, n])
			continue
		_by_key[key] = rec
	return _records


## The record for this (kind, district) pair, or null when the district has none authored.
static func find(kind_id: String, biome_id: String) -> ObjectiveLandmarkData:
	load_all()
	return _by_key.get(ObjectiveLandmarkData.make_key(kind_id, biome_id)) as ObjectiveLandmarkData


## Every loaded record. Loads on first access.
static func get_records() -> Array[ObjectiveLandmarkData]:
	load_all()
	return _records


static func get_count() -> int:
	load_all()
	return _records.size()


## Drops the cache so a test (or an authored-file change under `--editor`) re-reads the directory.
static func clear_cache() -> void:
	_records = []
	_by_key = {}
	_loaded = false
