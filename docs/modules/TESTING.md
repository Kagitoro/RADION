# Testing & Bugs

Модуль `TESTING`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Общие проверки, воспроизведение регрессий и доказательства. |
| Основные файлы | tests/smoke_runner.gd; home_smoke_test.gd; gameplay_smoke_test.gd; [persistence_migration_test](../../tests/persistence_migration_test.gd); [world_migration_audit](../../tests/world_migration_audit.gd); [world_migration_drive](../../tests/world_migration_drive.gd); visual_tour.gd; error_collector.gd; [SavePaths](../../scripts/persistence/save_paths.gd) |
| Публичные точки входа | SmokeRunner.run(), run_visual(); VisualTour.run(); SavePaths.file(), is_test_run(), clear_test_files(). |
| Зависимости | Затронутый модуль; Home как обычная точка запуска — см. [индекс](../MODULES.md) |
| Данные и сохранения | user://smoke_test/ для --smoke, --visual-smoke, --visual-tour*; docs/TASKS.md для багов. |
| Ограничения | Не считать headless доказательством визуала/звука/сети. Тур export/bake и world exporter изменяют файлы ресурсов; не запускать автоматически как read-only проверку. |
| Реализовано в коде | Smoke редактора/игры/restart, сбор ошибок движка, визуальные кадры и perf-тур. |
| Известные проблемы / неизвестное | Последний попытанный запуск 27.11 не состоялся: console launcher не нашёл основной Godot exe. Старые успешные записи не подтверждают текущую ревизию. |
| Проверка | godot --headless --path . -- --smoke; godot --path . -- --visual-smoke; godot --path . -- --visual-tour=rooms,street,actions,pose,grip; perf отдельно. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).

При визуальном тесте телефона мышь захвачена, а клики направляются по виртуальному курсору `menu_pointer`. `SmokeRunner.phone_motion()` передаёт относительное перемещение; абсолютная позиция InputEvent сама по себе не задаёт цель клика. Перед кликом phone_click включает режим экрана через ПКМ. PHONE_CONTROLS проверяет отдельные режимы обзора и UI, ходьбу в обоих режимах, границы курсора и отмену клика при переключении.

LS-047: [VisualTour](../../tests/visual_tour.gd) удерживает исходный AnimationPlayer и именованный клип, вручную продвигает его до точки съёмки, сохраняет метод-треки и ждёт `animation_finished`. Пустой или заменённый проигрыватель вызывает явную ошибку с кодом 1; проверки не пропускаются. Для smoke поз требуется четыре энергетика по числу кадров. Игровой FPViewModel ради тура не изменялся.
