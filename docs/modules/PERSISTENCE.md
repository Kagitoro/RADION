# Persistence & Reset

Модуль `PERSISTENCE`. Контракт сверен с исходниками 30.11.2026.

| Раздел | Контракт |
| --- | --- |
| Назначение | Пути сохранений, сброс прогресса и долговременное состояние районов. |
| Основные файлы | [SavePaths](../../scripts/persistence/save_paths.gd); [GameReset](../../scripts/persistence/game_reset.gd); [DistrictCheckpoint](../../scripts/persistence/district_checkpoint.gd); [DistrictPersistence](../../scripts/persistence/district_persistence.gd) |
| Публичные точки входа | SavePaths.file(), is_test_run(), clear_test_files(); GameReset.progress_files(), wipe_progress(), restart(); DistrictCheckpoint.load_checkpoint(), save_checkpoint(); DistrictPersistence.start(), capture(), restore(), checkpoint(). |
| Зависимости | WORLD (`DistrictRegistry`, `NightWorld`), NPC (`PartyEvents`), TRANSPORT (`RooftopDelivery`), HOUSE (`ProjectStorage`), MULTIPLAYER (`WalkSession`), STORY (`ArrivalIntro`), SHOPS (`StreetShop`) — см. [индекс](../MODULES.md). |
| Владелец состояния | Одиночная игра пишет `district_state_solo`, сервер сетевой игры — `district_state_host`; клиент не пишет снимок района. `SavePaths` перенаправляет smoke и visual туры в `user://smoke_test/`. |
| Формат | `DistrictCheckpoint` хранит версию 1 в двух чередующихся слотах `.0` и `.1`, с SHA-256 и поколением; временная запись — `.tmp`. Имена файлов и схема при переносе не менялись. |
| Ограничения | `GameReset` удаляет сюжет, позицию, деньги/запасы и solo районные слоты; настройки, музыкальная папка и редакторская расстановка дома сохраняются. При активной сетевой сессии список сброса не включает host районные слоты. Сетевой снимок не заменяет дисковый. |
| Проверка | `godot --headless --path . -- --smoke`: house layout save/load, восстановление двери, NPC, боя, оборудования и груза, повреждённого слота, затем UI-сброс/перезапуск. `godot --headless --path . --script res://tests/persistence_migration_test.gd -- --smoke` проверяет чтение слота версии 1 и раздельные solo/host файлы. Сетевой probe дополняет smoke. |

Исторический перечень остальных файлов сохранения — в [SAVE_DATA](../systems/SAVE_DATA.md); результаты запусков — в [STATUS](../STATUS.md).
