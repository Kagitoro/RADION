# Story & Quests

Модуль `STORY`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Вступление, сообщения и первое клубное выступление. |
| Основные файлы | scripts/arrival_intro.gd; arrival_cabin.gd; arrival_phone_ui.gd; samir_booking.gd; main_menu.gd |
| Публичные точки входа | ArrivalIntro.save_story(), update_objective(); SamirBooking.start(), advance(), finish(); MainMenu.save_checkpoint(); GameReset.progress_files(), restart(). |
| Зависимости | UI, PLAYER, CLUB, SHOPS, WORLD — см. [индекс](../MODULES.md) |
| Данные и сохранения | radion_story.cfg, radion_checkpoint.cfg через SavePaths; assets/story/voice и ambience; phone_messages. |
| Ограничения | Нет подтверждённого универсального quest engine. Сюжетные флаги и флаг выплаты лежат в разных файлах. |
| Реализовано в коде | Вступление, первый выход, сообщения, разговор с Самиром, первое выступление/повтор после провала. |
| Известные проблемы / неизвестное | Правила совместного прохождения и владельца сюжетного прогресса не согласованы; миграция старых сохранений требует проверки. |
| Проверка | smoke с проверкой restart; вручную вступление, загрузка checkpoint, победа/провал, повторный запуск. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
