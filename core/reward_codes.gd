extends Node
## Local prototype for code rewards. Codes must move to a server API before
## they can be trusted for real accounts or a public shop.

const DEMO_REWARDS := {
	"BLUESTRIKER-TESTE": {
		"item_id": "pulse_blue_skin",
		"name": "Pintura Azul — Pulse Rifle",
		"description": "Item de demonstração do Blue Striker.",
	}
}


func item_display_name(item_id: String) -> String:
	for reward: Dictionary in DEMO_REWARDS.values():
		if str(reward.item_id) == item_id:
			return str(reward.name)
	return item_id


func redeem(raw_code: String) -> Dictionary:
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
