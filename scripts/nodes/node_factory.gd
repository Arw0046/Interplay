extends RefCounted
class_name NodeFactory

static func make_node(t: BaseDialogueNode.NodeType, graph: GraphEdit, pos: Vector2) -> BaseDialogueNode:
	var n: BaseDialogueNode
	match t:
		BaseDialogueNode.NodeType.START: n = StartNode.new()
		BaseDialogueNode.NodeType.END: n = EndNode.new()
		BaseDialogueNode.NodeType.LINE: n = LineNode.new()
		BaseDialogueNode.NodeType.FAN: n = FanNode.new()
		BaseDialogueNode.NodeType.CHOICE: n = ChoiceNode.new()
		BaseDialogueNode.NodeType.CONDITION: n = ConditionNode.new()
		BaseDialogueNode.NodeType.BRANCH: n = BranchNode.new()
		_: n = LineNode.new()

	n.name = "%s_%d" % [BaseDialogueNode.NodeType.keys()[t], Time.get_unix_time_from_system()]
	graph.add_child(n)
	n.position_offset = pos

	_build_common_content(n)
	return n

static func _build_common_content(n: BaseDialogueNode) -> void:
	# Ensure a ContentRoot exists
	var root := VBoxContainer.new()
	root.name = "ContentRoot"
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	n.add_child(root)

	match n.node_type:
		BaseDialogueNode.NodeType.LINE:
			_config_line(n as LineNode, root)
		BaseDialogueNode.NodeType.CHOICE:
			_config_choice(n as ChoiceNode, root)
		BaseDialogueNode.NodeType.CONDITION:
			_config_condition(n as ConditionNode, root)
		BaseDialogueNode.NodeType.BRANCH:
			_config_branch(n as BranchNode, root)
		BaseDialogueNode.NodeType.FAN:
			_config_fan(n as FanNode, root)
		BaseDialogueNode.NodeType.START:
			var start_label := Label.new()
			start_label.text = "Start of dialogue."
			root.add_child(start_label)
		BaseDialogueNode.NodeType.END:
			var end_label := Label.new()
			end_label.text = "End of dialogue."
			root.add_child(end_label)

	EffectsUI.add_effects_panel(n, root)

static func _config_line(n: LineNode, root: VBoxContainer) -> void:
	var speaker := LineEdit.new()
	speaker.placeholder_text = "Speaker…"
	root.add_child(_row("Speaker", speaker))

	var text := TextEdit.new()
	text.custom_minimum_size = Vector2(0, 90)
	text.placeholder_text = "Line text…"
	root.add_child(text)

	n.bind_ui(speaker, text)

	# Localization key (line text)
	root.add_child(HSeparator.new())
	var key := LineEdit.new()
	key.placeholder_text = "text_key (optional)"
	key.text = n.text_key
	root.add_child(_row("Text Key", key))

	key.focus_exited.connect(func():
		_set_undo_string(n, "text_key", n.text_key, key.text, "Edit line text_key")
	)
	key.text_submitted.connect(func(_t: String):
		_set_undo_string(n, "text_key", n.text_key, key.text, "Edit line text_key")
	)

static func _config_choice(n: ChoiceNode, root: VBoxContainer) -> void:
	var choice := LineEdit.new()
	choice.placeholder_text = "Choice text…"
	root.add_child(_row("Text", choice))

	var consume := CheckBox.new()
	consume.text = "Consume"
	root.add_child(consume)

	n.bind_ui(choice, consume)

	# Localization key (choice text)
	root.add_child(HSeparator.new())
	var key := LineEdit.new()
	key.placeholder_text = "text_key (optional)"
	key.text = n.text_key
	root.add_child(_row("Text Key", key))

	key.focus_exited.connect(func():
		_set_undo_string(n, "text_key", n.text_key, key.text, "Edit choice text_key")
	)
	key.text_submitted.connect(func(_t: String):
		_set_undo_string(n, "text_key", n.text_key, key.text, "Edit choice text_key")
	)

static func _config_condition(n: ConditionNode, root: VBoxContainer) -> void:
	var kind := OptionButton.new()
	for k in ConditionNode.Kind.keys(): kind.add_item(k)
	root.add_child(_row("Kind", kind))

	var key := LineEdit.new()
	key.placeholder_text = "Skill or flag key…"
	root.add_child(_row("Key", key))

	var op := OptionButton.new()
	for o in ConditionNode.Op.keys(): op.add_item(o)
	root.add_child(_row("Op", op))

	var val := SpinBox.new()
	val.min_value = -999; val.max_value = 999; val.step = 1
	root.add_child(_row("Value", val))

	var flag := CheckBox.new()
	flag.text = "Flag must be true"
	root.add_child(flag)

	n.bind_ui(kind, key, op, val, flag)

static func _config_branch(_n: BranchNode, root: VBoxContainer) -> void:
	var lab := Label.new()
	lab.text = "Input FLOW + Condition(DATA) → Pass/Fail"
	lab.modulate.a = 0.8
	root.add_child(lab)

static func _config_fan(_n: FanNode, root: VBoxContainer) -> void:
	var lab := Label.new()
	lab.text = "Fans one input into multiple outputs."
	lab.modulate.a = 0.8
	root.add_child(lab)

static func _row(label: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(80, 0)
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row

static func _set_undo_string(node: BaseDialogueNode, prop: String, before: String, after: String, action_name: String) -> void:
	if before == after:
		return
	var ws = node.get_meta("workspace") if node.has_meta("workspace") else null
	if ws != null and ws.has_method("get_undo_redo"):
		var ur = ws.get_undo_redo()
		ur.create_action(action_name)
		ur.add_do_method(Callable(node, "set").bindv([prop, after]))
		ur.add_undo_method(Callable(node, "set").bindv([prop, before]))
		ur.commit_action()
	else:
		node.set(prop, after)
		node._touch()