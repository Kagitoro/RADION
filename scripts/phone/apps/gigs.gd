extends RefCounted

func build(phone) -> void:
	var intro: ArrivalIntro = phone.game.intro
	if not intro.opening_completed or intro.first_set_done:
		phone.add_text(tr("Нет доступных выступлений."))
		return
	phone.add_button(tr("RADION · Первый сет"), show_booking.bind(phone))

func show_booking(phone) -> void:
	var intro: ArrivalIntro = phone.game.intro
	phone.show_detail(tr("RADION · Первый сет"), "gigs")
	if intro.samir_confirmed:
		phone.add_card(tr("Выступление подтверждено"))
	elif intro.home_soundcheck_done:
		phone.add_card(tr("Подтвердите выступление у Самира на входе."))
	else:
		phone.add_card(tr("Сначала завершите домашний саундчек."))
