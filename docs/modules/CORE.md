# Core & Startup

Модуль `CORE`. Пути и контракты сверены с исходниками 30.11.2026.

| Раздел | Контракт |
| --- | --- |
| Назначение | Запуск главной сцены, порядок сборки систем, общие события и настройки, маршрутизация ввода и стартовое меню. |
| Основные файлы | [Home](../../scripts/core/home.gd); [NightGame](../../scripts/core/night_game.gd); [HomeControls](../../scripts/core/home_controls.gd); [GameEvents](../../scripts/core/game_events.gd); [GameSettings](../../scripts/core/game_settings.gd); [MainMenu](../../scripts/core/main_menu.gd); [home.tscn](../../home.tscn); [project.godot](../../project.godot) |
| Публичные точки входа | Home._ready(), set_modal(), set_overlay(), apply_item(); NightGame.setup(), interact(), handle_input(); HomeControls.handle(); GameEvents.notify(), refresh_hud(); GameSettings.language(), set_language(); MainMenu.setup(), show_menu(), save_checkpoint(). |
| Зависимости | HOUSE, WORLD, PLAYER, DJ, NPC, CLUB, TRANSPORT, PHONE, STORY, UI, PERSISTENCE, MULTIPLAYER. CORE собирает эти модули; их технические контракты — в [индексе](../MODULES.md). |
| Владелец состояния | `Home` владеет живой сценой и ссылками на подсистемы; `NightGame` — текущими игровыми экранами и интеракциями; `GameSettings` — `settings.cfg` через `SavePaths`; `MainMenu` — последней позицией `radion_checkpoint.cfg`. Autoload `GameEvents`, затем `WalkSession` переживают reload сцены. |
| Ограничения | `Home._ready()` строит мир и интерьер до `EditableWorld.apply()`, затем запускает smoke/visual/меню либо привязывает сетевую сцену. Смена этого порядка, имени глобального класса, UID или Autoload ломает существующие сцены и сетевую сборку. Графические `scripts/fx/`, `ui/`, `scripts/hud.gd` и сюжетные скрипты вступления остаются на своих местах. |
| Проверка | `godot --headless --path . -- --smoke` — запуск, меню, вступление, сюжетные флаги, сброс и новое начало; `godot --path . -- --visual-smoke` — кадры меню, вступления и UI; [сетевые probes](../../tools/probe_multiplayer_lifecycle.ps1) — запуск хоста, гостя и повторный вход. Фактические результаты — в [STATUS](../STATUS.md). |

Подробный порядок `Home._ready()` и слои редакторской карты описаны в [ARCHITECTURE](../ARCHITECTURE.md); не дублируйте его здесь.
