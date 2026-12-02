extends RefCounted

func build(phone) -> void:
	var intro: ArrivalIntro = phone.game.intro
	var threads := {}
	for message in intro.phone_messages:
		var parts := tr(message).split(" · ", true, 1)
		var sender := parts[0] if parts.size() == 2 else tr("Кир")
		if not threads.has(sender):
			threads[sender] = []
		threads[sender].append(parts[-1])
	if intro.opening_completed:
		threads[tr("Майя")] = [tr("Майя · Старое голосовое"), tr("Где ты? Ты сказал десять минут. Мы ждём уже сорок. Я поставила Нико. Перезвони.")]
	if threads.is_empty():
		phone.add_text(tr("Пока нет новых сообщений."))
	for sender in threads:
		var contact := str(sender)
		var messages: Array = threads[sender]
		phone.add_button(contact, open_thread.bind(phone, contact, messages))

func open_thread(phone, contact: String, messages: Array) -> void:
	phone.show_detail(contact, "messages")
	for message in messages:
		phone.add_card(message)
