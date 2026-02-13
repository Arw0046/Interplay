extends RefCounted
class_name GraphRunner

var graph: GraphEdit
var effects: EffectsExecutor
var consumed_choice: Dictionary = {}

var current: StringName = ""
var _nodes: Dictionary = {}
var _flow_out: Dictionary = {}
var _edge_fx_by_from: Dictionary = {}
var _edge_effects: Dictionary = {}

func setup(g: GraphEdit, fx: EffectsExecutor) -> void:
	graph = g
	effects = fx
	_index()

func _index() -> void:
	_nodes.clear()
	_flow_out.clear()
	_edge_fx_by_from.clear()

	for c in graph.get_children():
		if c is BaseDialogueNode:
			_nodes[c.name] = c
			_flow_out[c.name] = []
			_edge_fx_by_from[c.name] = []

	_edge_effects = graph.get_meta("edge_effects") if graph.has_meta("edge_effects") else {}

	for c in graph.get_connection_list():
		var from_name: StringName = c["from_node"]
		var to_name: StringName = c["to_node"]
		var fp := int(c["from_port"])
		var tp := int(c["to_port"])

		var a: BaseDialogueNode = _nodes.get(from_name, null)
		var b: BaseDialogueNode = _nodes.get(to_name, null)
		if a == null or b == null:
			continue

		if (a as BaseDialogueNode).get_output_kind(fp) == BaseDialogueNode.PORT_FLOW and (b as BaseDialogueNode).get_input_kind(tp) == BaseDialogueNode.PORT_FLOW:
			var k := "%s|%d|%s|%d" % [String(from_name), fp, String(to_name), tp]
			var fx_arr: Array = _edge_effects.get(k, [])
			(_flow_out[from_name] as Array).append({"from_port": fp, "to_node": to_name})
			(_edge_fx_by_from[from_name] as Array).append({"from_port": fp, "to_node": to_name, "effects": fx_arr})

func start() -> void:
	for n in _nodes.values():
		var dn := n as BaseDialogueNode
		if dn.node_type == BaseDialogueNode.NodeType.START:
			current = dn.name
			return
	current = ""

func get_view() -> Dictionary:
	if current == "":
		return {"state":"done"}

	var n := _nodes[current] as BaseDialogueNode

	# node effects on entry (simple: apply every time view is pulled; in game you'll guard with visit state)
	effects.apply_all(n.effects_get())

	match n.node_type:
		BaseDialogueNode.NodeType.START:
			return _advance_auto()
		BaseDialogueNode.NodeType.LINE:
			return _view_line(n as LineNode)
		BaseDialogueNode.NodeType.FAN:
			return _advance_auto()
		BaseDialogueNode.NodeType.CHOICE:
			return _view_choice(n as ChoiceNode)
		BaseDialogueNode.NodeType.CONDITION:
			return _advance_auto()
		BaseDialogueNode.NodeType.BRANCH:
			return _advance_branch(n as BranchNode)
		BaseDialogueNode.NodeType.END:
			return {"state":"end"}
		_:
			return {"state":"unknown"}

func _apply_edge_effects(from_name: StringName, from_port: int, to_name: StringName) -> void:
	for e in (_edge_fx_by_from.get(from_name, []) as Array):
		if int(e["from_port"]) == from_port and e["to_node"] == to_name:
			effects.apply_all(e.get("effects", []))
			return

func _advance_auto() -> Dictionary:
	var outs: Array = _flow_out.get(current, [])
	if outs.is_empty():
		return {"state":"stuck"}

	var next: StringName = outs[0]["to_node"]
	var fp := int(outs[0]["from_port"])
	_apply_edge_effects(current, fp, next)
	current = next
	return get_view()

func _collect_choices_from(start_node: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var visited: Dictionary = {}  # avoid loops

	var walk
	walk = func walk(node_name: StringName) -> void:
		if node_name == "" or visited.has(node_name):
			return
		visited[node_name] = true

		# Follow all FLOW edges out of this node
		for e in (_edge_fx_by_from.get(node_name, []) as Array):
			if int(e.get("from_kind", BaseDialogueNode.PORT_FLOW)) != BaseDialogueNode.PORT_FLOW:
				continue

			var to_name: StringName = e.get("to_node", "")
			if to_name == "":
				continue

			var n: BaseDialogueNode = _nodes.get(to_name, null)
			if n == null:
				continue

			match n.node_type:
				BaseDialogueNode.NodeType.CHOICE:
					out.append(to_name)

				BaseDialogueNode.NodeType.BRANCH:
					# Gate: only follow PASS if condition is true
					if _branch_ok(n as BranchNode):
						var pass_target := _get_first_flow_target(to_name, 0) # PASS port = 0
						if pass_target != "":
							walk.call(pass_target)
					# If false: do nothing (no fail, no stuck)

				_:
					# If you want, you can ignore other nodes here
					# or allow passthrough nodes
					pass

	walk.call(start_node)
	return out

func _branch_ok(bn: BranchNode) -> bool:
	# branch cond input port is 1 (DATA)
	var cond_name := _get_connected_node_to(bn.name, 1, BaseDialogueNode.PORT_DATA)
	if cond_name == "":
		return false

	var cn: BaseDialogueNode = _nodes.get(cond_name, null)
	if cn is ConditionNode:
		return _eval_condition(cn as ConditionNode)

	return false


func _get_first_flow_target(from_node: StringName, from_port: int) -> StringName:
	for e in (_edge_fx_by_from.get(from_node, []) as Array):
		if int(e.get("from_port", -1)) == from_port:
			# only follow FLOW edges
			if int(e.get("from_kind", BaseDialogueNode.PORT_FLOW)) != BaseDialogueNode.PORT_FLOW:
				continue
			return e.get("to_node", "")
	return ""

func _view_line(ln: LineNode) -> Dictionary:
	var outs: Array = _flow_out.get(current, [])

	# if multiple outgoing flow edges go to choicenodes, present them as choices
	var choice_list: Array = []
	for o in outs:
		var to_name: StringName = o["to_node"]
		var to_node = _nodes.get(to_name, null)

		# Direct choice
		if to_node is ChoiceNode:
			if consumed_choice.has(StringName(to_name)):
				continue
			var ch = to_node as ChoiceNode
			choice_list.append({
				"node": String(to_name),
				"text": _resolve_choice(ch),
				"_from_port": int(o["from_port"])
			})

		# Branch gate
		elif to_node is BranchNode:
			var bn = to_node as BranchNode

			# Evaluate condition
			var ok := false
			var cond_name := _get_connected_node_to(bn.name, 1, BaseDialogueNode.PORT_DATA)
			if cond_name != "":
				var cn = _nodes.get(cond_name, null)
				if cn is ConditionNode:
					ok = _eval_condition(cn as ConditionNode)

			var desired_port = 0 if ok else 1
			var branch_outs: Array = _flow_out.get(bn.name, [])
			for bo in branch_outs:
				if int(bo["from_port"]) != desired_port:
					continue

				var target_name: StringName = bo["to_node"]
				var target_node = _nodes.get(target_name, null)

				if target_node is ChoiceNode:
					if consumed_choice.has(target_name):
						continue
					var ch2 = target_node as ChoiceNode
					choice_list.append({
						"node": String(target_name),
						"text": _resolve_choice(ch2),
						"_from_port": int(bo["from_port"])
					})

	if choice_list.size() >= 1:
		return {
			"state": "choices",
			"speaker": _resolve_speaker(ln),
			"text": _resolve_line(ln),
			"choices": choice_list
		}

	return {
		"state":"line",
		"speaker": _resolve_speaker(ln),
		"text": _resolve_line(ln),
		"can_continue": true
	}

func choose_from_line(choice_node_name: StringName, from_port: int) -> void:
	_apply_edge_effects(current, from_port, choice_node_name)
	current = choice_node_name


func advance_from_line() -> void:
	_advance_auto()

func _view_fan_choices(fan_name: StringName) -> Dictionary:
	var fan_outs: Array = _flow_out.get(fan_name, [])
	var choices: Array = []

	for o in fan_outs:
		var to_name: StringName = o["to_node"]
		var to_node: BaseDialogueNode = _nodes.get(to_name, null)
		if to_node is ChoiceNode:
			var ch := to_node as ChoiceNode
			choices.append({"node": String(to_name), "text": _resolve_choice(ch)})

	return {
		"state":"choices",
		"speaker": (_resolve_speaker(_nodes[current] as LineNode)),
		"text": (_resolve_line(_nodes[current] as LineNode)),
		"choices": choices,
		"_fan": String(fan_name) # internal
	}

func choose_from_fan(choice_node_name: StringName) -> void:
	# Line -> Fan (edge effects) -> Choice (edge effects) -> Choice view
	# Apply edge effects line->fan (port 0), fan->choice (port from connection)
	var outs_line: Array = _flow_out.get(current, [])
	if outs_line.is_empty(): return
	var fan_name: StringName = outs_line[0]["to_node"]

	_apply_edge_effects(current, int(outs_line[0]["from_port"]), fan_name)

	# find fan edge to choice
	for o in (_flow_out.get(fan_name, []) as Array):
		if o["to_node"] == choice_node_name:
			_apply_edge_effects(fan_name, int(o["from_port"]), choice_node_name)
			current = choice_node_name
			return

func _view_choice(ch: ChoiceNode) -> Dictionary:
	return {
		"state":"choice_node",
		"text": _resolve_choice(ch),
		"consume": ch.consume,
		"can_continue": true
	}

func advance_from_choice() -> void:
	var n = _nodes.get(current, null)
	if n is ChoiceNode:
		var ch = n as ChoiceNode
		if ch.consume:
			consumed_choice[current] = true
	_advance_auto()

func _advance_branch(bn: BranchNode) -> Dictionary:
	# Evaluate condition node connected to bn port 1
	var cond_name := _get_connected_node_to(bn.name, 1, BaseDialogueNode.PORT_DATA)
	var pass_port := 0
	var fail_port := 1

	var ok := false
	if cond_name != "":
		var cn: BaseDialogueNode = _nodes.get(cond_name, null)
		if cn is ConditionNode:
			ok = _eval_condition(cn as ConditionNode)

	var desired_port := pass_port if ok else fail_port
	# Find out edge matching desired_port
	for e in (_edge_fx_by_from.get(bn.name, []) as Array):
		if int(e["from_port"]) == desired_port:
			var target: StringName = e["to_node"]
			effects.apply_all(e.get("effects", []))
			current = target
			return get_view()

	return {"state":"stuck"}

func _get_connected_node_to(to_name: StringName, to_port: int, kind: int) -> StringName:
	for c in graph.get_connection_list():
		if c["to_node"] == to_name and int(c["to_port"]) == to_port:
			var from_name: StringName = c["from_node"]
			var from_port := int(c["from_port"])
			var a: BaseDialogueNode = _nodes.get(from_name, null)
			if a is BaseDialogueNode and (a as BaseDialogueNode).get_output_kind(from_port) == kind:
				return from_name
	return ""

func _eval_condition(cn: ConditionNode) -> bool:
	match cn.kind:
		ConditionNode.Kind.SKILL:
			var v := int(effects.skills.get(cn.key, 0))
			return _cmp(v, cn.op, cn.value)
		ConditionNode.Kind.FLAG:
			var f := bool(effects.flags.get(cn.key, false))
			return f == cn.flag_is_true
		ConditionNode.Kind.ITEM:
			var qty = int(effects.items.get(cn.key, 0))
			return _cmp(qty, cn.op, cn.value)
		_:
			return false

func _cmp(a: int, op: int, b: int) -> bool:
	match op:
		ConditionNode.Op.GE: return a >= b
		ConditionNode.Op.GT: return a > b
		ConditionNode.Op.LE: return a <= b
		ConditionNode.Op.LT: return a < b
		ConditionNode.Op.EQ: return a == b
		ConditionNode.Op.NE: return a != b
	return false

func _resolve_line(ln: LineNode) -> String:
	if ln.text_key.strip_edges() != "":
		return "[%s]" % ln.text_key
	return ln.line_text

func _resolve_choice(ch: ChoiceNode) -> String:
	if ch.text_key.strip_edges() != "":
		return "[%s]" % ch.text_key
	return ch.choice_text

func _resolve_speaker(ln: LineNode) -> String:
	if ln.speaker_key.strip_edges() != "":
		return "[%s]" % ln.speaker_key
	return ln.speaker