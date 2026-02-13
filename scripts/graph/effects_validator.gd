extends RefCounted
class_name EffectsValidator

static func validate_effects_array(effects: Array, where: String, errors: Array[String], warnings: Array[String]) -> void:
	for i in range(effects.size()):
		var e_any = effects[i]
		if typeof(e_any) != TYPE_DICTIONARY:
			errors.append("%s: effect[%d] is not a Dictionary." % [where, i])
			continue
		var e: Dictionary = e_any
		var t := String(e.get("type",""))
		if t.is_empty():
			errors.append("%s: effect[%d] missing 'type'." % [where, i])
			continue

		match t:
			"SET_FLAG":
				_req_str(e, "key", where, i, errors)
				_req_bool(e, "value", where, i, errors)
			"GIVE_ITEM":
				_req_str(e, "item_id", where, i, errors)
				_req_int(e, "count", where, i, errors)
			"START_QUEST","COMPLETE_QUEST":
				_req_str(e, "quest_id", where, i, errors)
			_:
				warnings.append("%s: effect[%d] unknown type '%s' (ignored)." % [where, i, t])

static func _req_str(e: Dictionary, k: String, where: String, i: int, errors: Array[String]) -> void:
	if not e.has(k) or typeof(e[k]) != TYPE_STRING or String(e[k]).strip_edges().is_empty():
		errors.append("%s: effect[%d] '%s' must be non-empty String." % [where, i, k])

static func _req_bool(e: Dictionary, k: String, where: String, i: int, errors: Array[String]) -> void:
	if not e.has(k) or typeof(e[k]) != TYPE_BOOL:
		errors.append("%s: effect[%d] '%s' must be bool." % [where, i, k])

static func _req_int(e: Dictionary, k: String, where: String, i: int, errors: Array[String]) -> void:
	if not e.has(k) or (typeof(e[k]) != TYPE_INT and typeof(e[k]) != TYPE_FLOAT):
		errors.append("%s: effect[%d] '%s' must be int." % [where, i, k])