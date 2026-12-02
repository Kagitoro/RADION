extends RefCounted

const CityRetail := preload("res://scripts/economy/city_retail.gd")

func build(phone) -> void:
	phone.add_text(tr("Покупки доступны в шоуруме Deck Room."))
	for item in CityRetail.GEAR:
		phone.add_card(item[0], "$%d" % item[1])
	phone.add_card(tr("Аксессуары"), tr("Каталог аксессуаров пока недоступен."))
