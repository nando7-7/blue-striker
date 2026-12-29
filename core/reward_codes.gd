extends Node
## Server-backed rewards. With an API URL configured, code grants and mailbox
## state come from the Blue Striker service; local demo codes remain available
## for builds that have not been connected to a service yet.

const DEMO_REWARDS := {
	"BLUESTRIKER-TESTE": {
		"item_id": "pulse_blue_skin",
		"name": "Pintura Azul — Pulse Rifle",
		"description": "Item de demonstração do Blue Striker.",
	}
}

var verified: bool = false


func api_url() -> String:
	return str(ProjectSettings.get_setting("blue_striker/rewards_api_url", "")).strip_edges().trim_suffix("/")


func remote_enabled() -> bool:
	return not api_url().is_empty()


func sync_remote(player_name: String) -> Dictionary:
	if not remote_enabled():
		return {"ok": false, "message": "O serviço online de recompensas ainda não está configurado."}
	var result := await _request("/api/player/sync", {"player_id": MatchConfig.profile_uuid(), "name": player_name})
	if not result.ok:
		return result
	_apply_remote_player(result.data)
	return {"ok": true, "message": "Perfil sincronizado."}


func item_display_name(item_id: String) -> String:
	for reward: Dictionary in DEMO_REWARDS.values():
		if str(reward.item_id) == item_id:
			return str(reward.name)
	if item_id == "pulse_red_skin":
		return "Pintura Vermelha — Pulse Rifle"
	return item_id


func is_weapon_skin(item_id: String) -> bool:
	return item_id in ["pulse_blue_skin", "pulse_red_skin"]


func is_skin_equipped(item_id: String) -> bool:
	return str(Profile.data.data.get("equipped_skins", {}).get("pulse_rifle", "")) == item_id


func equip_skin(item_id: String) -> bool:
	if not is_weapon_skin(item_id) or not Profile.data.data.inventory.has(item_id) or Profile.read_only:
		return false
	Profile.data.data.equipped_skins["pulse_rifle"] = item_id
	return Profile.save() == OK


func redeem(raw_code: String) -> Dictionary:
	if remote_enabled():
		var result := await _request("/api/redeem", {"player_id": MatchConfig.profile_uuid(),
				"name": MatchConfig.profile_name(), "code": raw_code.strip_edges()})
		if not result.ok:
			return {"ok": false, "message": str(result.get("message", "Não consegui validar o código no servidor."))}
		_apply_remote_player(result.data.get("player", {}))
		return {"ok": true, "message": str(result.data.get("message", "Resgate concluído! Confira o correio."))}
	var code := raw_code.strip_edges().to_upper().replace(" ", "").replace("-", "")
	# Accept the sample code with or without its visual separator.
	var canonical := "BLUESTRIKER-TESTE" if code == "BLUESTRIKERTESTE" else raw_code.strip_edges().to_upper()
	if canonical in Profile.data.data.redeemed_codes:
		return {"ok": false, "message": "Esse código já foi resgatado neste perfil."}
	var reward: Dictionary = DEMO_REWARDS.get(canonical, {})
	if reward.is_empty():
		return {"ok": false, "message": "Código inválido ou ainda não disponível."}
	Profile.data.data.redeemed_codes.append(canonical)
	Profile.data.data.mailbox.append({
		"id": "reward-%d-%s" % [Time.get_unix_time_from_system(), canonical],
		"item_id": reward.item_id,
		"name": reward.name,
		"description": reward.description,
		"received_unix": int(Time.get_unix_time_from_system()),
		"claimed": false,
	})
	var err := Profile.save()
	if err != OK:
		Profile.data.data.redeemed_codes.erase(canonical)
		Profile.data.data.mailbox.pop_back()
		return {"ok": false, "message": "Não consegui salvar o resgate neste dispositivo."}
	return {"ok": true, "message": "Resgate concluído! O item chegou na caixa de correio."}


func claim(mail_id: String) -> Dictionary:
	if remote_enabled():
		var result := await _request("/api/mail/claim", {"player_id": MatchConfig.profile_uuid(), "mail_id": mail_id})
		if not result.ok:
			return {"ok": false, "message": str(result.get("message", "Não consegui receber esse item."))}
		_apply_remote_player(result.data.get("player", {}))
		return {"ok": true, "message": str(result.data.get("message", "Item recebido e guardado no inventário."))}
	if Profile.read_only:
		return {"ok": false, "message": "Este perfil está somente para leitura."}
	for mail: Dictionary in Profile.data.data.mailbox:
		if str(mail.get("id", "")) != mail_id:
			continue
		if bool(mail.get("claimed", false)):
			return {"ok": false, "message": "Esse item já foi recebido."}
		var item_id := str(mail.get("item_id", ""))
		var added_item: bool = not item_id.is_empty() and not Profile.data.data.inventory.has(item_id)
		mail.claimed = true
		if added_item:
			Profile.data.data.inventory.append(item_id)
		var err := Profile.save()
		if err != OK:
			mail.claimed = false
			if added_item:
				Profile.data.data.inventory.erase(item_id)
			return {"ok": false, "message": "Não consegui salvar o item neste dispositivo."}
		return {"ok": true, "message": "Item recebido e guardado no inventário."}
	return {"ok": false, "message": "Mensagem não encontrada."}


func _apply_remote_player(player: Dictionary) -> void:
	verified = bool(player.get("verified", false))
	if not player.has("mailbox") or not player.has("inventory"):
		return
	Profile.data.data.mailbox = Array(player.mailbox).duplicate(true)
	Profile.data.data.inventory = Array(player.inventory).duplicate()
	Profile.save()


func _request(path: String, payload: Dictionary) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = 15.0
	add_child(request)
	var err := request.request(api_url() + path, PackedStringArray(["Content-Type: application/json", "Accept: application/json"]),
			HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		request.queue_free()
		return {"ok": false, "message": "Não consegui iniciar a conexão com o servidor."}
	var response: Array = await request.request_completed
	request.queue_free()
	var response_code: int = int(response[1])
	var parsed := JSON.new()
	if parsed.parse((response[3] as PackedByteArray).get_string_from_utf8()) != OK or not parsed.data is Dictionary:
		return {"ok": false, "message": "O servidor retornou uma resposta inválida."}
	var data: Dictionary = parsed.data
	if response_code < 200 or response_code >= 300:
		return {"ok": false, "message": str(data.get("error", "Falha ao falar com o servidor."))}
	return {"ok": true, "data": data}
