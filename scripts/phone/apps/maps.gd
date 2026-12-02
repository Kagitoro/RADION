extends RefCounted

const BOUNDS := Rect2(-79,-51,87,87)
const ACCENT := Color("#79d6ff")
var game: NightGame
var map_view: Control
var selected := -1

func build(phone) -> void:
	game = phone.game
	map_view = Control.new()
	map_view.custom_minimum_size.y = 255
	map_view.draw.connect(draw_map)
	phone.body.add_child(map_view)
	var locations := ItemList.new()
	locations.custom_minimum_size.y = 315
	locations.add_theme_constant_override("v_separation", 10)
	for place in places(game):
		locations.add_item(place[0])
	if selected >= 0:
		locations.select(selected)
	locations.item_selected.connect(func(index):
		selected = index
		map_view.queue_redraw()
	)
	phone.body.add_child(locations)

func places(game: NightGame) -> Array:
	var world := game.home.night_world
	var subway := SubwayStation.OPENING.get_center()
	var target := Vector3.ZERO
	if game.intro.home_soundcheck_done and not game.intro.first_set_done:
		target = world.street.to_local(world.nightclub.staff[2].global_position)
	return [
		[tr("Дом"),Vector3.ZERO],
		["RADION",world.nightclub.position+Vector3(0,0,Nightclub.ENTRY_Z)],
		["Night Shop",world.shop.position],
		["Northside Supermarket",world.retail[0].position+Vector3(0,0,5)],
		["Deck Room",world.retail[1].position-Vector3(0,0,4.5)],
		[tr("Метро"),Vector3(subway.x,0,subway.y)],
		[tr("Миссия: %s") % game.intro.objective.text if game.intro.objective.visible else tr("Миссия: первый вечер"),target],
		["Skyline Rooftop", world.delivery.tower.position + Vector3(2.53,0,9.6)],
	]

func map_point(point: Vector3) -> Vector2:
	var relative := (Vector2(point.x,point.z)-BOUNDS.position)/BOUNDS.size
	return Vector2(12,10)+relative.clamp(Vector2.ZERO,Vector2.ONE)*(map_view.size-Vector2(24,20))

func draw_map() -> void:
	map_view.draw_rect(Rect2(Vector2.ZERO,map_view.size),Color("#202c35"))
	var route := NightDistrict.TRAFFIC_ROUTE
	for i in range(route.size()):
		map_view.draw_line(map_point(route[i]),map_point(route[(i+1)%route.size()]),Color("#667282"),8,true)
	map_view.draw_line(map_point(Vector3(-54,0,-22)),map_point(Vector3(-55.3,0,-45)),Color("#667282"),6,true)
	var player := game.home.night_world.street.to_local(game.home.player.global_position)
	var list := places(game)
	if selected>=0:
		map_view.draw_dashed_line(map_point(player),map_point(list[selected][1]),ACCENT,2,5)
	for i in range(list.size()):
		map_view.draw_circle(map_point(list[i][1]),6 if i==selected else 4,Color("#f7b771") if i==6 else Color("#a4e6b8"))
	map_view.draw_circle(map_point(player),5,ACCENT)
