extends RefCounted

func build(phone) -> void:
	phone.add_switch(tr("24-часовой формат"), phone.clock_24h, phone.set_clock_format)
	phone.add_switch(tr("Тёплые обои"), phone.warm_wallpaper, phone.set_wallpaper)
