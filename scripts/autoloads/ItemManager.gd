extends Node

const CATALOG: Dictionary = {
	&"goggles": {
		"name": "goggles",
		"description": "should keep some water out of your eyes",
		"sprite": "res://assets/sprites/goggles.png",
	},
	&"pocketstones": {
		"name": "pocket stones",
		"description": "shiny, but the weight adds up",
		"sprite": "res://assets/sprites/pocketstones.png",
		"always_available": true,  # in the lost and found from the start; never spawns
	},
	&"paperboat": {
		"name": "paper boat",
		"description": "a kid probably made this on a field trip",
		"sprite": "res://assets/sprites/paperboat.png",
	},
	&"strangewig": {
		"name": "strange wig",
		"description": "found tangled in the tide, still pretty wet",
		"sprite": "res://assets/sprites/strangewigfloat.png",
	},
	&"rainstick": {
		"name": "rainstick",
		"description": "seems like a native american artifact",
		"sprite": "res://assets/sprites/rainstick.png",
	},
	&"stoppedwatch": {
		"name": "stopped watch",
		"description": "the hands haven't moved in a while",
		"sprite": "res://assets/sprites/stoppedwatch.png",
		"requires": {&"arrival": 1},  # endings reached before it can wash ashore
	},
	&"conch": {
		"name": "conch shell",
		"description": "sounds like somebody's in there",
		"sprite": "res://assets/sprites/conch.png",
		"requires": {&"drown": 2},
	},
}

const SAVE_PATH: String = "user://lost_and_found.json"

var collected: Array[StringName] = []
var enabled:   Array[StringName] = []

func _ready() -> void:
	_load()

func is_collected(id: StringName) -> bool:
	# "always_available" items sit in the lost and found from the start and never
	# wash ashore (is_collected == true keeps them out of pick_for_spawn).
	return id in collected or CATALOG.get(id, {}).get("always_available", false)

func is_enabled(id: StringName) -> bool:
	return id in enabled

func collect(id: StringName) -> void:
	if not is_collected(id):
		collected.append(id)
		_save()

func set_enabled(id: StringName, state: bool) -> void:
	if state and not is_enabled(id):
		enabled.append(id)
	elif not state:
		enabled.erase(id)

func pick_for_spawn() -> StringName:
	# Only spawn items not already in the lost and found. Items flagged
	# "repeatable" in the catalog can still wash ashore after being collected.
	var pool: Array[StringName] = []
	for id: StringName in CATALOG:
		if (not is_collected(id) or CATALOG[id].get("repeatable", false)) and _is_unlocked(id):
			pool.append(id)
	if pool.is_empty():
		return &""
	return pool[randi() % pool.size()]

func _is_unlocked(id: StringName) -> bool:
	var needs: Dictionary = CATALOG[id].get("requires", {})
	for ending: StringName in needs:
		if int(GameManager.ending_counts.get(ending, 0)) < needs[ending]:
			return false
	return true

func _save() -> void:
	var data: Dictionary = {
		"collected": collected.map(func(x: StringName) -> String: return str(x)),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		file.close()

func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		return
	var text: String = file.get_as_text()
	file.close()
	var result: Variant = JSON.parse_string(text)
	if not result is Dictionary:
		return
	var data: Dictionary = result as Dictionary
	if data.has("collected"):
		for s: Variant in data["collected"]:
			var id: StringName = StringName(str(s))
			if id in CATALOG and not is_collected(id):
				collected.append(id)
