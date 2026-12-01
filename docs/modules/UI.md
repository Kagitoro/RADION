# UI

Модуль `UI`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | HUD, меню, инвентарь и локализация. Игровой телефон описан в [PHONE](PHONE.md). |
| Основные файлы | [NightGame](../../scripts/core/night_game.gd); [HUD](../../scripts/hud.gd); [ui](../../ui/); [locale](../../locale/) |
| Публичные точки входа | Home.set_modal(), set_overlay(); BackpackPanel.open(), close(); GameSettings.set_language(); GameEvents.notify(), refresh_hud(). |
| Зависимости | PLAYER, DJ, STORY, SHOPS, MULTIPLAYER, PHONE — см. [индекс](../MODULES.md) |
| Данные и сохранения | ui/theme.tres, UIKit; settings.cfg. |
| Ограничения | Русский исходник и tr() при отображении; переведённый label не сохранять как ключ. Не ломать захват мыши и Tab при переходах. |
| Реализовано в коде | Радиальное меню, рюкзак, настройки/пауза и чат. |
| Известные проблемы / неизвестное | Курсор, удержание Tab и разные размеры окна требуют ручного контроля. |
| Проверка | smoke; visual-smoke; visual-tour=plan; вручную Tab→инвентарь, ru/en. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
