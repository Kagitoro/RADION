# Карта модулей

Карточки краткие: назначение, файлы, точки входа, зависимости, данные, ограничения, реализация, проблемы и проверка. Все пути относительно папки с project.godot. Названия модулей не требуют физического перемещения скриптов.

| ID | Модуль | Когда читать |
| --- | --- | --- |
| WORLD | [World & Global Map](modules/WORLD.md) | Сборка города, улиц и метро. |
| HOUSE | [House & Interiors](modules/HOUSE.md) | Дом, планировка, проёмы и редактор интерьера. |
| PLAYER | [Player & Interaction](modules/PLAYER.md) | Движение, камера, взаимодействия и локальные действия. |
| DJ | [DJ & Audio](modules/DJ.md) | Общее управление деками и игровым звуком. |
| NPC | [NPC & Parties](modules/NPC.md) | Домашняя толпа, настроение, разговоры и ситуации. |
| CLUB | [Nightclub & Career](modules/CLUB.md) | Клубная площадка, смена и начало карьеры. |
| TRANSPORT | [Transport & Rooftop](modules/TRANSPORT.md) | Игровой грузовик, груз, трафик и башня. |
| SHOPS | [Shops & Economy](modules/SHOPS.md) | Магазины, деньги, запасы и покупки. |
| MULTIPLAYER | [Multiplayer](modules/MULTIPLAYER.md) | Сессия ENet, права и репликация мира. |
| MODELS | [Models & Animations](modules/MODELS.md) | Импорт, риги, позы тела и FP-анимации. |
| UI | [UI](modules/UI.md) | HUD, меню, инвентарь и локализация. |
| PHONE | [Phone System](modules/PHONE.md) | Игровой телефон, его приложения, модель и экран в интро. |
| STORY | [Story & Quests](modules/STORY.md) | Вступление, сообщения и первое клубное выступление. |
| GRAPHICS | [Graphics & Optimization](modules/GRAPHICS.md) | Общий визуальный стиль, свет, зеркало и стоимость кадра. |
| TESTING | [Testing & Bugs](modules/TESTING.md) | Общие проверки, воспроизведение регрессий и доказательства. |

Общие файлы: Home соединяет большинство модулей; NightGame — PLAYER/UI/PHONE/DJ/CLUB/STORY/SHOPS; GuestModel — MODELS/PLAYER/NPC/TRANSPORT; WalkGameState — MULTIPLAYER/DJ/NPC/WORLD. Перед правкой такого файла назовите затронутые модули.

Чаты Codex — рабочие обсуждения, не отдельные копии проекта. Канонический контекст хранится в этих файлах; ответственность чата не означает автоматическое владение всеми файлами модуля.

Прежние docs/systems/* сохранены без перемещения; для нового контракта открывайте карточку здесь. TASKS.md, ASSETS.md и production/RELEASE_READINESS.md сохраняют свои отдельные назначения.
