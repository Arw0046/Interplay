extends VBoxContainer
class_name EffectsListEditor

const TYPES := ["SET_FLAG","GIVE_ITEM","TAKE_ITEM", "START_QUEST","COMPLETE_QUEST"]

var _effects: Array = []
var _on_change: Callable

func set_effects(effects: Array, on_change: Callable) -> void:
	_effects = effects.duplicate(true)
	_on_change = on_change
	_rebuild()

func _rebuild() -> void:
	for c in get_children():
		c.queue_free()

	var header := HBoxContainer.new()
	add_child(header)

	var title := Label.new()
	title.text = "Effects"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var btn_add := Button.new()
	btn_add.text = "+ Add"
	btn_add.pressed.connect(func():
		_effects.append({"type":"SET_FLAG","key":"FlagName","value":true})
		_commit()
		_rebuild()
	)
	header.add_child(btn_add)

	if _effects.is_empty():
		var empty := Label.new()
		empty.text = "(No effects)"
		empty.modulate.a = 0.75
		add_child(empty)
		return

	for i in range(_effects.size()):
		var e: Dictionary = _effects[i]
		add_child(_card(i, e))

func _card(i: int, e: Dictionary) -> Control:
	var p := PanelContainer.new()
	var box := VBoxContainer.new()
	p.add_child(box)

	var top := HBoxContainer.new()
	box.add_child(top)

	var dd := OptionButton.new()
	for t in TYPES: dd.add_item(t)
	top.add_child(dd)

	var cur := String(e.get("type","SET_FLAG"))
	var idx := TYPES.find(cur)
	dd.select(idx if idx != -1 else 0)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var del := Button.new()
	del.text = "Remove"
	top.add_child(del)

	var body := VBoxContainer.new()
	box.add_child(body)

	del.pressed.connect(func():
		_effects.remove_at(i)
		_commit()
		_rebuild()
	)

	dd.item_selected.connect(func(_x: int):
		var t := dd.get_item_text(dd.selected)
		_effects[i] = _normalize(e, t)
		_commit()
		_rebuild()
	)

	_build_fields(i, _effects[i], body)
	return p

func _build_fields(i: int, e: Dictionary, body: VBoxContainer) -> void:
	for c in body.get_children():
		c.queue_free()
	var t := String(e.get("type","SET_FLAG"))

	match t:
		"SET_FLAG":
			var key := LineEdit.new()
			key.text = String(e.get("key",""))
			body.add_child(key)

			var dd := OptionButton.new()
			dd.add_item("true"); dd.add_item("false")
			dd.select(0 if bool(e.get("value", true)) else 1)
			body.add_child(dd)

			key.focus_exited.connect(func():
				e["key"] = key.text
				_effects[i] = e
				_commit()
			)
			dd.item_selected.connect(func(_x: int):
				e["value"] = (dd.selected == 0)
				_effects[i] = e
				_commit()
			)

		"GIVE_ITEM":
			var item := LineEdit.new()
			item.text = String(e.get("item_id",""))
			body.add_child(item)

			var count := SpinBox.new()
			count.min_value = -999; count.max_value = 999; count.step = 1
			count.value = int(e.get("count", 1))
			body.add_child(count)

			item.focus_exited.connect(func():
				e["item_id"] = item.text
				_effects[i] = e
				_commit()
			)
			count.value_changed.connect(func(_v: float):
				e["count"] = int(count.value)
				_effects[i] = e
				_commit()
			)

		"TAKE_ITEM":
			var item := LineEdit.new()
			item.text = String(e.get("item_id",""))
			body.add_child(item)

			var count := SpinBox.new()
			count.min_value = -999; count.max_value = 999; count.step = 1
			count.value = int(e.get("count", 1))
			body.add_child(count)

			item.focus_exited.connect(func():
				e["item_id"] = item.text
				_effects[i] = e
				_commit()
			)
			count.value_changed.connect(func(_v: float):
				e["count"] = int(count.value)
				_effects[i] = e
				_commit()
			)

		"START_QUEST","COMPLETE_QUEST":
			var q := LineEdit.new()
			q.text = String(e.get("quest_id",""))
			body.add_child(q)

			q.focus_exited.connect(func():
				e["quest_id"] = q.text
				_effects[i] = e
				_commit()
			)

func _normalize(old: Dictionary, t: String) -> Dictionary:
	var e := {"type": t}
	match t:
		"SET_FLAG":
			e["key"] = String(old.get("key","FlagName"))
			e["value"] = bool(old.get("value", true))
		"GIVE_ITEM", "TAKE_ITEM":
			e["item_id"] = String(old.get("item_id","item_id"))
			e["count"] = int(old.get("count", 1))
		"START_QUEST","COMPLETE_QUEST":
			e["quest_id"] = String(old.get("quest_id","quest_id"))
	return e

func _commit() -> void:
	if _on_change.is_valid():
		_on_change.call(_effects.duplicate(true))