# Multiplayer

Модуль `MULTIPLAYER`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Сессия ENet, права и репликация мира. |
| Основные файлы | scripts/walk_session.gd; walk_game_state.gd; ui/chat_box.gd |
| Публичные точки входа | WalkSession.host(), join(address), leave(), bind_world(), can_control_decks(), send_chat(), toggle_map_door(), operate_party_lights(); WalkGameState.snapshot(), apply_snapshot(), station_snapshot(), apply_station(). |
| Зависимости | WORLD, HOUSE, PLAYER, DJ, NPC, TRANSPORT — см. [индекс](../MODULES.md) |
| Данные и сохранения | UDP 27880; MAX_PLAYERS=6 (хост +5); poses, crowd, delivery, game state в памяти; nickname в settings.cfg. |
| Ограничения | Autoload переживает reload сцены. Пульт контролирует хост; запросы дверей/света валидируются сервером. Передача snapshot не является сохранением. |
| Реализовано в коде | IP host/join, чат, имена, аватары, двери, вечеринка, станции и отдельные потоки толпы/транспорта. |
| Известные проблемы / неизвестное | Тест полного подключения/вместимости не подтверждён; файлы музыки не пересылаются, snapshot индексный и не имеет проверенной миграции. |
| Проверка | Два отдельных процесса: join, поздний вход, выход/возврат; затем хост+5 и отказ седьмому. Smoke не покрывает реальную сеть. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
