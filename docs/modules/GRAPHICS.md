# Graphics & Optimization

Модуль `GRAPHICS`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Общий визуальный стиль, свет, зеркало и стоимость кадра. |
| Основные файлы | scripts/fx/visual_quality.gd; fx/house_occlusion.gd; scene_finish.gd; addons/lowpoly_import; assets/house_lights.tscn |
| Публичные точки входа | VisualQuality.apply(), plaster(), surfaces(); HouseOcclusion.build(); SceneFinish.setup_mirror(), sync_ceilings(). |
| Зависимости | WORLD, HOUSE, MODELS, PLAYER, UI — см. [индекс](../MODULES.md) |
| Данные и сохранения | project.godot; GameSettings.graphics(); GLB .import; шейдеры assets/fx; HDR неба. |
| Ограничения | Стилизованный low poly, матовые материалы, гранёные формы. Уровни качества и эффекты зависят от рендерера. Не считать fallback подтверждённым только по README. |
| Реализовано в коде | Уровни графики, динамический бюджет теней, окклюдеры, зеркало через viewport, импортное упрощение. |
| Известные проблемы / неизвестное | LS-014: мигающая полоса без установленной причины. Реальная GPU/CPU стоимость и паритет renderer требуют замера. |
| Проверка | visual-tour=perf; rooms/street; вручную зеркало/тени; фиксировать GPU, renderer, разрешение. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
