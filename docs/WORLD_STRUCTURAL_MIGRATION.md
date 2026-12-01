# Контроль структурного переноса WORLD · 30.11.2026

Эта запись фиксирует сравнение до и после переноса файлов. Технический контракт мира остаётся в [WORLD](modules/WORLD.md).

## До переноса

Контрольная точка Git: `checkpoint before WORLD migration 2026-11-30`. Она включает все текущие пользовательские правки и жилой район. Область переноса — 11 корневых скриптов ниже; `home.gd`, `night_game.gd`, `walk_session.gd`, `walk_game_state.gd` и содержимое сцен не перемещаются.

| Скрипт `scripts/*.gd` | UID | SHA-256 до переноса |
| --- | --- | --- |
| `district_registry` | `uid://mk7x18ia1auv` | `4a168eba6d94cffbe979b5b8284590c9c323167d3dbde0c993c54830fde7f6b7` |
| `editable_world` | `uid://dxi8tkpcgvnsu` | `b753b67f2124515b9c61972d203779029516335fe19c7888f775419d333b050c` |
| `industrial_district` | `uid://coxocube05dc2` | `b14ef2e12cfe0440c786e77efa6cbc1a533f20252759385db2cf103c1ee88e67` |
| `industrial_plan` | `uid://7ul5efbgi3lb` | `e1f68b38c51b294e9d39e7c6795a4682624c298361dd7b4a108457601d7e70a1` |
| `industrial_stream` | `uid://b75j8xdqcxtvs` | `19ccb7e29687e4e6f3f79604e6c3a4ddb9bad7bf60ba78c06444af2f9e25a5dc` |
| `map_door` | `uid://jxuqcru8m8ei` | `8a3b1fb7330cd9d89d3a1091f2cb56538c84842d59d8f21f280d0da93e28ca89` |
| `night_district` | `uid://b2jh1nn8hocji` | `31792fc0fd46f8fc769d275ee0173e48c5fff5cc97398465a7afb1b9d8c62365` |
| `night_world` | `uid://ddgvv81qcfb2m` | `94482eb204dcc9dd1da10b8674cb4514da51bfe686fb92420ac7e620f3f32fc1` |
| `residential_district` | `uid://2a6vxbg8arl0` | `040b5e1ccf115c2f45d9546c9cca46f23c970bd251dfc68e2f770e648c8c0329` |
| `subway_station` | `uid://bdxbae8xfntfd` | `3030b1e89c66c1bc85eb7b18181d4b7d2df6f2544c4536be8b41af9ab6a87f0f` |
| `world_object_index` | `uid://ctmo15r88swm7` | `50c221a67bfad3c214d870e03c14c2287f541f96724973f0dcacb59e25e80933` |

| Сцена | SHA-256 до переноса |
| --- | --- |
| `city_editable.scn` | `9bef5d100b28f19401f1287c0c9bbd8d1c5601bbe949672008ac1a6e869138c1` |
| `radion_world_map.scn` | `9eaa5a087e51737c23daafebf8fb75d61f8e6cd325bea92c1d74bcd8a7a0cb56` |
| `map_additions.tscn` | `ae85b907279fb7ff55a600b188dcc96ab0216d589fe6fbb5d08b74e038a3a175` |
| `home.tscn` | `f13a969e3d00599fe875773bcf38d11a89f7b5d9114ec48365ebaf6443cf2a3b` |

Регистрация в `NightWorld.register_districts()` идёт в порядке `house`, `central`, `metro`, `skyline`, `industrial_south`, `residential_north`. Доступ к районам задают `DistrictRegistry`, а стабильные объекты — `radion_object_id`. Код жилого района содержит ID `residential_north` и назначает ID строениям и припаркованным машинам. Снимок `city_editable.scn` до переноса: 9 377 узлов, 9 044 записей manifest и столько же уникальных активных целей, 332 архивные цели, 0 дубликатов и 0 отсутствующих целей, 67 корневых детей. Команда: `godot --headless --path . --script res://tests/world_migration_audit.gd`.

Прямых ресурсных ссылок на переносимые скрипты до переноса — 21. Они расположены в `scripts/` (включая HOUSE, PERSISTENCE, TRANSPORT и MULTIPLAYER), `tests/`, `tools/`, `assets/map_door.tscn` и `assets/city/industrial_plan.tres`; `project.godot` не ссылается на них как Autoload. При переносе обновлять только эти ссылки и текстовые указатели документации.

Baseline Godot 4.7.2:

| Проверка | Исход |
| --- | --- |
| `--headless --path . -- --smoke` | Код 0, `RADION_SMOKE objects=206 inventory=45 catalog=17 errors=[]`; `EDITABLE_WORLD applied=1 additions=1`, `RESIDENTIAL_CONNECTION`, `DISTRICT_ACTORS`, `DISTRICT_PERSISTENCE 20 recreations`, `ROOM_MOVE`. Suite также проверяет поезд метро, коллизии, груз и новый запуск. |
| `--path . -- --visual-tour=street,world` | Код 0, `RADION_TOUR ready`. Шесть исходных кадров центра, промрайона, Skyline, жилого района и метро сохранены локально в `.godot/world_migration_baseline/`. |
| `tools/probe_stream_multiplayer.ps1` | Шесть процессов, полная загрузка и экспериментальный стриминг: в каждом режиме шесть `RESULT`, все `errors=0`, `lost=false`; в стриминге зафиксированы переходы фаз 0–3. Логи в `radion-stream-compare-38ed974a-326d-4be5-9239-0479cef13934` под системным Temp. |

Графические кадры и временные сетевые логи остаются локальными диагностическими артефактами, не частью репозитория.

## После переноса

11 скриптов с исходными UID расположены в `scripts/world/`. Изменения содержимого ограничены строками `res://scripts/world/*.gd` вместо прежних путей: обратная подстановка этих строк дала исходный SHA-256 для каждого из 11 скриптов; UID совпали все. Прямые ресурсные ссылки обновлены в вызывающих скриптах, сцене двери, ресурсе плана, тестах и инструментах. Порядок шести вызовов `DistrictRegistry.register()` и ID `residential_north` не изменились. Ни одна сцена не пересоздавалась и не сохранялась; SHA-256 всех четырёх сцен из таблицы выше совпал после переноса.

| Проверка | Сравнение с исходным состоянием |
| --- | --- |
| Аудит `city_editable.scn` | Те же 9 377 узлов, 9 044 активные цели, 332 архивные, 0 дубликатов и 0 отсутствующих; снимок загрузился и создал экземпляр. |
| Godot editor `--headless --editor --path . --scene res://city_editable.scn --quit` | Код 0, ошибок открытия не выведено; сохранение сцены не запускалось. Это проверка запуска редактора и чтения ресурса, а не ручная правка в интерфейсе. |
| Smoke | Тот же код 0 и `RADION_SMOKE objects=206 inventory=45 catalog=17 errors=[]`; совпали сообщения об editable world, жилом проезде, районных акторах, 20 пересозданиях и перемещении комнаты. Suite также проверил метро, коллизии, двери, груз и сброс. |
| `visual-tour=street,world` | Код 0, `RADION_TOUR ready`; просмотрены пары кадров промрайона, Skyline, жилого района и метро. Геометрия и видимые ориентиры совпадают. PNG не побайтно одинаковы из-за динамического кадра. |
| Пикап через стык Skyline → `residential_north` | Один и тот же [тест](../tests/world_migration_drive.gd) в отдельной копии до и в рабочей копии после: код 0, `x=-55.30 y=0.05 z=-69.50 district=residential_north`. Тест запускался с отдельными каталогами `APPDATA`. |
| Шесть игроков, исходный маршрут | До/после: шесть `RESULT` в каждом из режимов полной загрузки и экспериментального стриминга, везде `errors=0`, `lost=false`. |
| Шесть разных районов | Тестовый маршрут дополнен `residential_north` вместо повторного `central` и одинаково запущен в изолированной копии до переноса и после. Оба режима в обеих копиях: шесть `RESULT`, `errors=0`, `lost=false`; хост видит все шесть ID; в стриминге зафиксированы фазы 0–3. |
| Ссылки | 53 Markdown-файла, 0 битых относительных ссылок; 0 прямых ссылок на прежние `res://scripts/*.gd` из перенесённого набора. |

Сетевой лог сравнения шести разных районов до переноса — `radion-stream-compare-9c9e7b01-281f-4932-b8e4-34ee21ac6472`, после — `radion-stream-compare-cb350891-fdd6-4c01-81e7-200daac5255b` под системным Temp. Пики числа видимых поз в переходной фазе различались по времени доставки, но устойчивые проверки ожидаемой видимости прошли без ошибок. Отдельная рабочая копия `LS_WORLD_before` создана для повторяемого сравнения; исходные пользовательские правки остаются в основной копии и контрольной точке Git.
