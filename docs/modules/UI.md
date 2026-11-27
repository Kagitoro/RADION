# UI & Phone

Модуль `UI`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | HUD, меню, инвентарь, телефон и локализация. |
| Основные файлы | scripts/night_game.gd; hud.gd; radion_phone.gd; radion_phone_model.gd; ui/*; locale/* |
| Публичные точки входа | Home.set_modal(), set_overlay(); Phone.open(), close(), show_page(); BackpackPanel.open(), close(); GameSettings.set_language(); GameEvents.notify(), refresh_hud(). |
| Зависимости | PLAYER, DJ, STORY, SHOPS, MULTIPLAYER — см. [индекс](../MODULES.md) |
| Данные и сохранения | ui/theme.tres, UIKit; settings.cfg; phone_messages из ArrivalIntro; позиции карты от мира. |
| Ограничения | Русский исходник и tr() при отображении; переведённый label не сохранять как ключ. Не ломать захват мыши и Tab при переходах. |
| Реализовано в коде | Радиальное меню, рюкзак, настройки/пауза, чат, сообщения/новости/карта телефона. |
| Известные проблемы / неизвестное | README не перечисляет телефон в своей карте систем; курсор/удержание Tab и разные размеры окна требуют ручного контроля. |
| Проверка | smoke; visual-smoke; visual-tour=plan; вручную Tab→инвентарь, телефон→закрытие, ru/en. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
