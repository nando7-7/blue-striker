class_name RewardsPanel
extends Control
## In-game demo code redemption and mailbox.

signal closed

var _code_edit: LineEdit
var _status: Label
var _mail_list: VBoxContainer
var _inventory: Label
var _skin_actions: VBoxContainer
var _claim_status: Label
var _back: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(UiStyle.BG, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	var head := HBoxContainer.new()
	root.add_child(head)
	var title := UiStyle.label("Códigos e correio", &"HeaderLabel")
	title.add_theme_font_size_override("font_size", 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_back = UiStyle.menu_button("Voltar")
	_back.pressed.connect(close)
	head.add_child(_back)
	var help := UiStyle.label("Resgate um código. O item chega aqui e pode ser recebido no inventário.", &"DimLabel")
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(help)
	var redeem_row := HBoxContainer.new()
	redeem_row.add_theme_constant_override("separation", 10)
	root.add_child(redeem_row)
	_code_edit = LineEdit.new()
	_code_edit.placeholder_text = "Digite o código"
	_code_edit.max_length = 48
	_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_edit.custom_minimum_size.y = 52
	_code_edit.text_submitted.connect(func(_text: String) -> void: _redeem())
	redeem_row.add_child(_code_edit)
	var redeem := UiStyle.menu_button("Resgatar", &"PrimaryButton")
	redeem.pressed.connect(_redeem)
	redeem_row.add_child(redeem)
	_status = UiStyle.label("", &"DimLabel")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status)
	var section := UiStyle.label("Caixa de correio", &"HeaderLabel")
	section.add_theme_font_size_override("font_size", 28)
	root.add_child(section)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_mail_list = VBoxContainer.new()
	_mail_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mail_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_mail_list)
	_claim_status = UiStyle.label("", &"DimLabel")
	root.add_child(_claim_status)
	_inventory = UiStyle.label("", &"DimLabel")
	_inventory.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_inventory)
	_skin_actions = VBoxContainer.new()
	_skin_actions.add_theme_constant_override("separation", 6)
	root.add_child(_skin_actions)
	visible = false


func open() -> void:
	_status.text = ""
	_claim_status.text = ""
	visible = true
	_code_edit.grab_focus()
	if RewardCodes.remote_enabled():
		var result: Dictionary = await RewardCodes.sync_remote(MatchConfig.profile_name())
		if not result.ok:
			_status.text = str(result.get("message", "Servidor de recompensas indisponível."))
			_status.add_theme_color_override("font_color", UiStyle.WARN)
	_refresh()


func close() -> void:
	visible = false
	closed.emit()


func _redeem() -> void:
	var result: Dictionary = await RewardCodes.redeem(_code_edit.text)
	_status.text = str(result.message)
	_status.add_theme_color_override("font_color", UiStyle.GOOD if result.ok else UiStyle.WARN)
	if result.ok:
		_code_edit.clear()
		_refresh()


func _refresh() -> void:
	for child in _mail_list.get_children():
		child.queue_free()
	var mail: Array = Profile.data.data.get("mailbox", [])
	if mail.is_empty():
		_mail_list.add_child(UiStyle.label("Nenhuma mensagem por enquanto.", &"DimLabel"))
	for message: Dictionary in mail:
		var card := PanelContainer.new()
		card.theme_type_variation = &"CardPanel"
		_mail_list.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(UiStyle.label(str(message.get("name", "Item")), &"HeaderLabel"))
		info.add_child(UiStyle.label(str(message.get("description", "")), &"DimLabel"))
		var claim := UiStyle.menu_button("Receber", &"PrimaryButton")
		claim.disabled = bool(message.get("claimed", false))
		if claim.disabled:
			claim.text = "Recebido"
		else:
			claim.pressed.connect(_claim.bind(str(message.get("id", ""))))
		row.add_child(claim)
	var inventory: Array = Profile.data.data.get("inventory", [])
	var names := PackedStringArray()
	for item_id: String in inventory:
		names.append(RewardCodes.item_display_name(item_id))
	_inventory.text = "Inventário: %s" % (", ".join(names) if not names.is_empty() else "vazio")
	for child in _skin_actions.get_children():
		child.queue_free()
	for item_id: String in inventory:
		if not RewardCodes.is_weapon_skin(item_id):
			continue
		var skin_row := HBoxContainer.new()
		_skin_actions.add_child(skin_row)
		skin_row.add_child(UiStyle.label(RewardCodes.item_display_name(item_id), &"DimLabel"))
		var equip := UiStyle.menu_button("Equipado" if RewardCodes.is_skin_equipped(item_id) else "Equipar",
				&"PrimaryButton")
		equip.disabled = RewardCodes.is_skin_equipped(item_id)
		equip.pressed.connect(func() -> void:
			RewardCodes.equip_skin(item_id)
			_refresh())
		skin_row.add_child(equip)


func _claim(mail_id: String) -> void:
	var result: Dictionary = await RewardCodes.claim(mail_id)
	_claim_status.text = str(result.message)
	_claim_status.add_theme_color_override("font_color", UiStyle.GOOD if result.ok else UiStyle.WARN)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
