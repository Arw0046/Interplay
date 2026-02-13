extends AcceptDialog
class_name PlayDialog

const dev_sheets_scene = preload("res://scenes/dev_char_sheet.tscn")


var _runner: GraphRunner
var _fx: EffectsExecutor

var _speaker: Label
var _text: RichTextLabel
var _choices: VBoxContainer
var _btn_continue: Button

func setup(_ws: Node) -> void:
	title = "Play / Debug"
	if get_child_count() == 0:
		_build()

func _build() -> void:
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(820, 520)
	add_child(root)

	_speaker = Label.new()
	_speaker.text = ""
	_speaker.add_theme_font_size_override("font_size", 18)
	root.add_child(_speaker)

	_text = RichTextLabel.new()
	_text.custom_minimum_size = Vector2(0, 140)
	_text.size_flags_vertical = Control.SIZE_FILL
	root.add_child(_text)

	root.add_child(HSeparator.new())

	_choices = VBoxContainer.new()
	_choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_choices)

	_btn_continue = Button.new()
	_btn_continue.text = "Continue"
	root.add_child(_btn_continue)

	_btn_continue.pressed.connect(_on_continue)

func open_from_graph(graph: GraphEdit) -> void:
	_fx = EffectsExecutor.new()
	_runner = GraphRunner.new()
	_runner.setup(graph, _fx)
	_runner.start()

	var dev_sheet = dev_sheets_scene.instantiate()
	add_child(dev_sheet)

	dev_sheet.set_as_top_level(true)
	dev_sheet.bind_effects(_runner.effects)

	dev_sheet.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	dev_sheet.offset_left = -340
	dev_sheet.offset_right = -10
	dev_sheet.offset_top = 10
	dev_sheet.offset_bottom = 440

	popup_centered()
	_refresh()

func _clear_choices() -> void:
	for c in _choices.get_children():
		c.queue_free()

func _refresh() -> void:
	_clear_choices()

	var view := _runner.get_view()
	var state := String(view.get("state",""))

	if state == "end" or state == "done":
		_speaker.text = ""
		_text.text = "End."
		_btn_continue.disabled = true
		return

	_btn_continue.disabled = false

	if state == "line":
		_speaker.text = String(view.get("speaker",""))
		_text.text = String(view.get("text",""))
		return

	if state == "choices":
		_speaker.text = String(view.get("speaker",""))
		_text.text = String(view.get("text",""))
		var choices: Array = view.get("choices", [])
		for ch in choices:
			var b := Button.new()
			b.text = String(ch.get("text","(choice)"))
			_choices.add_child(b)
			var node_name := StringName(String(ch.get("node","")))
			var fp = int (ch.get("_from_port", 0))
			b.pressed.connect(func():
				_runner.choose_from_line(node_name, fp)
				_runner.advance_from_choice()
				_refresh()
			)
		_btn_continue.disabled = true
		return



	if state == "choice_node":
		_speaker.text = ""
		_text.text = String(view.get("text",""))
		return

	_speaker.text = ""
	_text.text = "State: %s" % state

func _on_continue() -> void:
	var view := _runner.get_view()
	var state := String(view.get("state",""))

	if state == "line":
		_runner.advance_from_line()
	elif state == "choice_node":
		_runner.advance_from_choice()
	_refresh()