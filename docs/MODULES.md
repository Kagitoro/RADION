# Карта модулей

Карточки краткие: назначение, файлы, точки входа, зависимости, данные, ограничения, реализация, проблемы и проверка. Все пути относительно папки с project.godot. После структурной миграции основные скрипты размещены в предметных каталогах `scripts/`; UI, эффекты и сюжетные скрипты сохраняют прежние пути, указанные в карточках.

| ID | Модуль | Когда читать |
| --- | --- | --- |
| CORE | [Каталог](../scripts/core/), [контракт](modules/CORE.md), [Home](../scripts/core/home.gd) | Запуск сцены, общее состояние, ввод, меню и настройки. |
| WORLD | [Каталог](../scripts/world/), [контракт](modules/WORLD.md), [NightWorld](../scripts/world/night_world.gd) | Сборка города, улиц и метро. |
| HOUSE | [Каталог](../scripts/house/), [контракт](modules/HOUSE.md), [планировка](../scripts/house/room_layout.gd) | Дом, планировка, проёмы и редактор интерьера. |
| PERSISTENCE | [Каталог](../scripts/persistence/), [контракт](modules/PERSISTENCE.md), [контрольная точка](../scripts/persistence/district_checkpoint.gd) | Пути сохранений, сброс прогресса и состояние районов. |
| PLAYER | [Каталог](../scripts/player/), [контракт](modules/PLAYER.md), [Player](../scripts/player/player.gd) | Движение, камера, взаимодействия и локальные действия. |
| DJ | [Каталог](../scripts/dj/), [контракт](modules/DJ.md), [DJStation](../scripts/dj/dj_station.gd) | Общее управление деками и игровым звуком. |
| NPC | [Каталог](../scripts/npc/), [контракт](modules/NPC.md), [Party](../scripts/npc/party.gd) | Домашняя толпа, настроение, разговоры и ситуации. |
| CLUB | [Каталог](../scripts/club/), [контракт](modules/CLUB.md), [Nightclub](../scripts/club/nightclub.gd) | Клубная площадка, смена и начало карьеры. |
| TRANSPORT | [Каталог](../scripts/transport/), [контракт](modules/TRANSPORT.md), [RooftopDelivery](../scripts/transport/rooftop_delivery.gd) | Игровой грузовик, груз, трафик и башня. |
| SHOPS | [Каталог экономики](../scripts/economy/), [контракт](modules/SHOPS.md), [магазин](../scripts/economy/street_shop.gd) | Магазины, деньги, запасы и покупки. |
| MULTIPLAYER | [Каталог](../scripts/multiplayer/), [контракт](modules/MULTIPLAYER.md), [WalkSession](../scripts/multiplayer/walk_session.gd) | Сессия ENet, права и репликация мира. |
| MODELS | [Каталог](../scripts/models/), [контракт](modules/MODELS.md), [GuestModel](../scripts/models/guest_model.gd) | Импорт, риги, позы тела и FP-анимации. |
| UI | [UI](modules/UI.md) | HUD, меню, инвентарь и локализация. |
| PHONE | [Каталог](../scripts/phone/), [контракт](modules/PHONE.md), [игровой телефон](../scripts/phone/radion_phone.gd) | Игровой телефон, его приложения, модель и экран в интро. |
| STORY | [Story & Quests](modules/STORY.md) | Вступление, сообщения и первое клубное выступление. |
| GRAPHICS | [Graphics & Optimization](modules/GRAPHICS.md) | Общий визуальный стиль, свет, зеркало и стоимость кадра. |
| TESTING | [Testing & Bugs](modules/TESTING.md) | Общие проверки, воспроизведение регрессий и доказательства. |

Общие файлы: Home соединяет большинство модулей; NightGame — PLAYER/UI/PHONE/DJ/CLUB/STORY/SHOPS; GuestModel — MODELS/PLAYER/NPC/TRANSPORT; WalkGameState — MULTIPLAYER/DJ/NPC/WORLD. Перед правкой такого файла назовите затронутые модули.

Чаты Codex — рабочие обсуждения, не отдельные копии проекта. Канонический контекст хранится в этих файлах; ответственность чата не означает автоматическое владение всеми файлами модуля.

Прежние docs/systems/* сохранены без перемещения; для нового контракта открывайте карточку здесь. TASKS.md, ASSETS.md и production/RELEASE_READINESS.md сохраняют свои отдельные назначения.
