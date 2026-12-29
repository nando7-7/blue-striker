extends Node
## Adds the Brazilian Portuguese UI translations and follows the device locale.

const PATH := "res://locale/pt_BR.json"


func _ready() -> void:
	if OS.get_locale_language().to_lower() != "pt":
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not parsed is Dictionary:
		push_warning("Could not load Brazilian Portuguese translations")
		return
	var translation := Translation.new()
	translation.locale = "pt_BR"
	for key: Variant in parsed:
		translation.add_message(str(key), str(parsed[key]))
	TranslationServer.add_translation(translation)
	TranslationServer.set_locale("pt_BR")
