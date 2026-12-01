# House & Interiors

Модуль `HOUSE`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Дом, планировка, проёмы и редактор интерьера. |
| Основные файлы | [Home](../../scripts/core/home.gd); [RoomLayout](../../scripts/house/room_layout.gd); [ProjectStorage](../../scripts/house/project_storage.gd); [Plan](../../scripts/house/plan.gd); [Openings](../../scripts/house/openings.gd); [Construction](../../scripts/house/construction.gd); [KitchenFinish](../../scripts/house/kitchen_finish.gd); [BathroomRefit](../../scripts/house/bathroom_refit.gd); [StudioUpgrade](../../scripts/house/studio_upgrade.gd) |
| Публичные точки входа | Home.apply_item(); ProjectStorage.snapshot(), load_project(), save_project(), record_change(), undo(); RoomLayout.finish_room_move(), finish_room_resize(). |
| Зависимости | WORLD, PLAYER, DJ, NPC, GRAPHICS, PERSISTENCE (`SavePaths`) — см. [индекс](../MODULES.md) |
| Данные и сохранения | house.glb + assets/layout.json; assets/house/default_layout.json; user://radion_home.json; assets/house_lights.tscn. |
| Ограничения | layout.json описывает узлы/каталог, default_layout.json — редакторскую расстановку. Изменение плана останавливает вечеринку через record_change(). |
| Реализовано в коде | Перестановка и размер комнат/предметов, проёмы, undo, сохранение, интерьерные дополнения. |
| Известные проблемы / неизвестное | Нужна ручная проверка проходов, стыков и коллизий после снимка. Исторический план из чата не является автоматически применённой картой. |
| Проверка | HomeSmokeTest через smoke; visual-tour=rooms,plan; вручную save/load и проходы. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
