extends RefCounted

func build(phone) -> void:
	phone.add_card(tr("Наличные"), "$%d" % phone.game.home.party.cash)
	phone.add_card(tr("История операций"), tr("Журнал операций пока недоступен."))
