# DJ & Audio

Модуль `DJ`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Общее управление деками и игровым звуком. |
| Основные файлы | [DeckHost](../../scripts/dj/deck_host.gd); [DJStation](../../scripts/dj/dj_station.gd); [DJLibrary](../../scripts/dj/dj_library.gd); [DeckScope](../../scripts/dj/deck_scope.gd); [DeckCrate](../../scripts/dj/deck_crate.gd); [SpeakerBox](../../scripts/dj/speaker_box.gd); [FPSounds](../../scripts/fx/fp_sounds.gd); [Player](../../scripts/player/player.gd) |
| Публичные точки входа | DeckHost: deck, laptop, music[2], music_bus, music_gain; track_titles(), track_bpm(), near_deck(), laptop_screen(), box(), cylinder(). DJStation.open(), close(), load_file(), toggle_deck(), seek(), set_eq(), set_filter(), apply_mix(). |
| Зависимости | NPC, CLUB, UI, MULTIPLAYER — см. [индекс](../MODULES.md) |
| Данные и сохранения | assets/party и клубные треки; внешние MP3/WAV/OGG; user://dj_library.cfg; AudioServer-шины. |
| Ограничения | Party и Nightclub наследуют DeckHost; новая площадка должна соблюдать этот контракт. Локальный файл хоста не передаётся клиенту. |
| Реализовано в коде | Две деки, библиотека, кроссфейдер, EQ, темп, cue/loops, эффекты, спектр. |
| Известные проблемы / неизвестное | Наличие вызова playback не доказывает слышимость/качество. Сетевой пользовательский источник не поддержан текущим snapshot. |
| Проверка | smoke; visual-tour=sounds; вручную обе деки и слышимый результат EQ/кроссфейдера. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
