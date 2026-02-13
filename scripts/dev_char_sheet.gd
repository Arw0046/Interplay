extends PanelContainer
class_name DevCharacterSheet

var effects_ref = null

@onready var skills_grid: GridContainer = $VBoxContainer/SkillsGrid
@onready var flags_grid: GridContainer = $VBoxContainer/FlagsGrid
@onready var items_box: VBoxContainer = $VBoxContainer/ItemsBox

@onready var add_item_key: LineEdit = $VBoxContainer/HBoxContainer/AddItemKey
@onready var add_item_qty: SpinBox = $VBoxContainer/HBoxContainer/AddItemQty
@onready var add_item_btn: Button = $VBoxContainer/HBoxContainer/AddItemBtn

@onready var refresh_btn: Button = $VBoxContainer/RefreshBtn

func _ready() -> void:
    refresh_btn.pressed.connect(_rebuild)
    add_item_btn.pressed.connect(_on_add_item)
    _rebuild()

func bind_effects(effects) -> void:
    effects_ref = effects
    _rebuild()

func _on_add_item() -> void:
    if effects_ref == null:
        return
    var k := add_item_key.text.strip_edges()
    if k == "":
        return
    effects_ref.items[k] = int(add_item_qty.value)
    _rebuild()

func _rebuild() -> void:
    if effects_ref == null:
        return
   
    _clear(skills_grid)
    _clear(flags_grid)
    _clear(items_box)

    # ----- Skills -----
    for k in effects_ref.skills.keys():
        var key_lbl := Label.new()
        key_lbl.text = str(k)
        skills_grid.add_child(key_lbl)

        var spin := SpinBox.new()
        spin.min_value = -999
        spin.max_value = 999
        spin.step = 1
        spin.value = int(effects_ref.skills[k])
        spin.value_changed.connect(func(v):
            effects_ref.skills[k] = int(v)
        )
        skills_grid.add_child(spin)

    # ----- Flags -----
    for k in effects_ref.flags.keys():
        var key_lbl := Label.new()
        key_lbl.text = str(k)
        flags_grid.add_child(key_lbl)

        var cb := CheckBox.new()
        cb.button_pressed = bool(effects_ref.flags[k])
        cb.toggled.connect(func(on):
            effects_ref.flags[k] = on
        )
        flags_grid.add_child(cb)

    # ----- Items -----
    for k in effects_ref.items.keys():
        var row := HBoxContainer.new()

        var lbl := Label.new()
        lbl.text = str(k)
        lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(lbl)

        var count := SpinBox.new()
        count.min_value = 0
        count.max_value = 999
        count.step = 1
        count.value = int(effects_ref.items[k])
        count.value_changed.connect(func(v):
            effects_ref.items[k] = int(v)
        )
        row.add_child(count)

        var del := Button.new()
        del.text = "X"
        del.pressed.connect(func():
            effects_ref.items.erase(k)
            _rebuild()
        )
        row.add_child(del)

        items_box.add_child(row)

func _clear(n: Node) -> void:
    for c in n.get_children():
        n.remove_child(c)
        c.queue_free()