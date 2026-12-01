# Nightclub & Career

Модуль `CLUB`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Клубная площадка, смена и начало карьеры. |
| Основные файлы | [Nightclub](../../scripts/club/nightclub.gd); [ClubShift](../../scripts/club/club_shift.gd); [SamirBooking](../../scripts/club/samir_booking.gd); [ArrivalIntro](../../scripts/arrival_intro.gd) |
| Публичные точки входа | Nightclub.open_venue(), track_titles(), near_deck(); ClubShift.begin_event(), resolve(), assign_staff(); связка first_booking_complete() → StreetShop.pay_first_booking(). |
| Зависимости | DJ, NPC, STORY, SHOPS, MULTIPLAYER — см. [индекс](../MODULES.md) |
| Данные и сохранения | Balance, клубные ресурсы; story.cfg и supplies.cfg через владельцев STORY/SHOPS. |
| Ограничения | DeckHost общий с домом, но правила смены отдельные. Победа и выплата — разные переходы. |
| Реализовано в коде | Трёхминутная смена, оценка микса, инциденты/персонал, первая сюжетная выплата $40. |
| Известные проблемы / неизвестное | Повторяемая карьера не подтверждена; награда и общий прогресс в кооперативе требуют согласования. |
| Проверка | smoke; LS-004/010 — ручное прохождение смены и проверка результата/выплаты. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
