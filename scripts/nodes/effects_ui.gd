extends RefCounted
class_name EffectsUI

class EffectsPanelController:
	var node: BaseDialogueNode
	var list: VBoxContainer

	func _init(n: BaseDialogueNode, l: VBoxContainer) ->void:
		node = n
		list = l

	func safe_add(parent: Node, child: Node) -> void:
		if parent == null or not is_instance_valid(parent):
			return
		parent.add_child.call_deferred(child)

	func rebuild() -> void:
		if list == null or not is_instance_valid(list):
			return
		if node == null or not is_instance_valid(node):
			return
		
		for c in list.get_children():
			c.queue_free()
		var fx := node.effects_get()
		if fx.is_empty():
			var empty := Label.new()
			empty.text = "(No effects)"
			empty.modulate.a = 0.75
			safe_add(list, empty)
			return

		var cb = Callable(self, "rebuild")
		for i in range(fx.size()):
			if typeof(fx[i]) != TYPE_DICTIONARY:
				continue
			var card = EffectsUI._make_effect_card(node, i, fx[i], cb)
			safe_add(list, card)

		node.call_deferred("reset_size")


static func add_effects_panel(node: BaseDialogueNode, root: VBoxContainer) -> void:
	root.add_child(HSeparator.new())

	var header := HBoxContainer.new()
	root.add_child(header)

	var lbl := Label.new()
	lbl.text = "Effects"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(lbl)

	var add_btn := Button.new()
	add_btn.text = "+ Add"
	header.add_child(add_btn)

	var list := VBoxContainer.new()
	list.name = "EffectsList"
	root.add_child(list)

	var ctrl = EffectsPanelController.new(node, list)
	list.set_meta("effects_panel_ctrl", ctrl)
	var rebuild_cb = Callable(ctrl,"rebuild")

	add_btn.pressed.connect(func():
		var before := node.effects_copy()
		var after := before.duplicate(true)
		after.append({"type":"SET_FLAG","key":"FlagName","value":true})
		_commit(node, before, after, "Add effect")
		rebuild_cb.call()
	)

	rebuild_cb.call()

static func _commit(node: BaseDialogueNode, before: Array, after: Array, action_name: String) -> void:
	var ws = node.get_meta("workspace") if node.has_meta("workspace") else null
	if ws != null and ws.has_method("get_undo_redo"):
		var ur = ws.get_undo_redo()
		ur.create_action(action_name)
		ur.add_do_method(node._set_effects_raw.bind(after))
		ur.add_undo_method(node._set_effects_raw.bind(before))
		ur.commit_action()
	else:
		node._set_effects_raw(after)

static func _make_effect_card(node: BaseDialogueNode, index: int, effect: Dictionary, rebuild: Callable) -> Control:
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	panel.add_child(box)

	var top := HBoxContainer.new()
	box.add_child(top)

	var dd := OptionButton.new()
	for t in ["SET_FLAG","GIVE_ITEM","TAKE_ITEM", "START_QUEST","COMPLETE_QUEST"]:
		dd.add_item(t)
	top.add_child(dd)

	var cur := String(effect.get("type","SET_FLAG"))
	var sel := ["SET_FLAG","GIVE_ITEM","TAKE_ITEM", "START_QUEST","COMPLETE_QUEST"].find(cur)
	dd.select(sel if sel != -1 else 0)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var del := Button.new()
	del.text = "Remove"
	top.add_child(del)

	var body := VBoxContainer.new()
	box.add_child(body)

	del.pressed.connect(func():
		var before := node.effects_copy()
		var after := before.duplicate(true)
		if index >= 0 and index < after.size():
			after.remove_at(index)
		_commit(node, before, after, "Remove effect")
		rebuild.call()
	)

	var set_effect = func set_effect(ne: Dictionary, action_name: String = "Edit effect") -> void:
		var before := node.effects_copy()
		var after := before.duplicate(true)
		after[index] = ne
		_commit(node, before, after, action_name)
		rebuild.call()

	dd.item_selected.connect(func(_i: int):
		var t := dd.get_item_text(dd.selected)
		var ne := _normalize(effect, t)
		set_effect.call(ne, "Change effect type")
	)

	_build_body(node, index, effect, body, set_effect, dd.get_item_text(dd.selected))
	return panel

static func _normalize(old: Dictionary, t: String) -> Dictionary:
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

static func _build_body(_node: BaseDialogueNode, _index: int, effect: Dictionary, body: VBoxContainer, set_effect: Callable, t: String) -> void:
	for c in body.get_children():
		c.queue_free()

	match t:
		"SET_FLAG":
			var row := HBoxContainer.new(); body.add_child(row)
			row.add_child(_lbl("Key", 60))
			var key := LineEdit.new()
			key.text = String(effect.get("key",""))
			key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(key)

			var row2 := HBoxContainer.new(); body.add_child(row2)
			row2.add_child(_lbl("Value", 60))
			var dd := OptionButton.new()
			dd.add_item("true"); dd.add_item("false")
			dd.select(0 if bool(effect.get("value", true)) else 1)
			row2.add_child(dd)

			key.focus_exited.connect(func():
				var ne := _normalize(effect, "SET_FLAG")
				ne["key"] = key.text
				ne["value"] = (dd.selected == 0)
				set_effect.call(ne)
			)
			key.text_submitted.connect(func(_t2: String):
				var ne := _normalize(effect, "SET_FLAG")
				ne["key"] = key.text
				ne["value"] = (dd.selected == 0)
				set_effect.call(ne)
			)
			dd.item_selected.connect(func(_i: int):
				var ne := _normalize(effect, "SET_FLAG")
				ne["key"] = key.text
				ne["value"] = (dd.selected == 0)
				set_effect.call(ne)
			)

		"GIVE_ITEM":
			var row := HBoxContainer.new(); body.add_child(row)
			row.add_child(_lbl("Item", 60))
			var item := LineEdit.new()
			item.text = String(effect.get("item_id",""))
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(item)

			var row2 := HBoxContainer.new(); body.add_child(row2)
			row2.add_child(_lbl("Count", 60))
			var count := SpinBox.new()
			count.min_value = -999; count.max_value = 999; count.step = 1
			count.value = int(effect.get("count", 1))
			row2.add_child(count)

			item.focus_exited.connect(func():
				var ne := _normalize(effect, "GIVE_ITEM")
				ne["item_id"] = item.text
				ne["count"] = int(count.value)
				set_effect.call(ne)
			)
			item.text_submitted.connect(func(_t2: String):
				var ne := _normalize(effect, "GIVE_ITEM")
				ne["item_id"] = item.text
				ne["count"] = int(count.value)
				set_effect.call(ne)
			)
			count.value_changed.connect(func(_v: float):
				var ne := _normalize(effect, "GIVE_ITEM")
				ne["item_id"] = item.text
				ne["count"] = int(count.value)
				set_effect.call(ne)
			)

		"TAKE_ITEM":
			var row := HBoxContainer.new(); body.add_child(row)
			row.add_child(_lbl("Item", 60))
			var item := LineEdit.new()
			item.text = String(effect.get("item_id",""))
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(item)

			var row2 := HBoxContainer.new(); body.add_child(row2)
			row2.add_child(_lbl("Count", 60))
			var count := SpinBox.new()
			count.min_value = -999; count.max_value = 999; count.step = 1
			count.value = int(effect.get("count", 1))
			row2.add_child(count)

			item.focus_exited.connect(func():
				var ne := _normalize(effect, "TAKE_ITEM")
				ne["item_id"] = item.text
				ne["count"] = int(count.value)
				set_effect.call(ne)
			)
			item.text_submitted.connect(func(_t2: String):
				var ne := _normalize(effect, "TAKE_ITEM")
				ne["item_id"] = item.text
				ne["count"] = int(count.value)
				set_effect.call(ne)
			)
			count.value_changed.connect(func(_v: float):
				var ne := _normalize(effect, "TAKE_ITEM")
				ne["item_id"] = item.text
				ne["count"] = int(count.value)
				set_effect.call(ne)
			)

		"START_QUEST","COMPLETE_QUEST":
			var row := HBoxContainer.new(); body.add_child(row)
			row.add_child(_lbl("Quest", 60))
			var q := LineEdit.new()
			q.text = String(effect.get("quest_id",""))
			q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(q)

			q.focus_exited.connect(func():
				var ne := _normalize(effect, t)
				ne["quest_id"] = q.text
				set_effect.call(ne)
			)
			q.text_submitted.connect(func(_t2: String):
				var ne := _normalize(effect, t)
				ne["quest_id"] = q.text
				set_effect.call(ne)
			)

static func _lbl(t: String, w: float) -> Label:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(w, 0)
	return l