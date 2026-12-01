# Player & Interaction

Модуль `PLAYER`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Движение, камера, взаимодействия и локальные действия. |
| Основные файлы | [Player](../../scripts/player/player.gd); [StageGestures](../../scripts/player/stage_gestures.gd); [NightGame](../../scripts/core/night_game.gd); [HomeControls](../../scripts/core/home_controls.gd); [PlacementGhost](../../scripts/house/placement_ghost.gd); [PartyConsumables](../../scripts/npc/party_consumables.gd) |
| Публичные точки входа | Player.move_to(), look_motion(), mouth_anchor(), vomit(); NightGame.interact(); Home.set_modal(), set_overlay(); Party.take(), use_held(), throw_held(). |
| Зависимости | HOUSE, UI, MODELS, NPC, MULTIPLAYER — см. [индекс](../MODULES.md) |
| Данные и сохранения | Input Map project.godot; настройки GameSettings; checkpoint MainMenu; текущие позы в памяти. |
| Ограничения | Разные пути FP-рук и отражённого тела; блокировка ввода при модальном UI обязательна. |
| Реализовано в коде | Ходьба/бег/прыжок, действия E, размещение предметов, расходники, шаги по поверхности. |
| Известные проблемы / неизвестное | LS-014–018: полоса перед камерой, клиппинг/отражение/материалы/шаги — репорты, актуальность требует воспроизведения. |
| Проверка | smoke; visual-tour=actions,pose,grip; вручную FP и зеркало в одной фазе. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
