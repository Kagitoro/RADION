# Models & Animations

Модуль `MODELS`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Импорт, риги, позы тела и FP-анимации. |
| Основные файлы | scripts/guest_model.gd; fx/fp_hand.gd; fx/fp_view_model.gd; fx/fp_props.gd; addons/lowpoly_import; tools/blender |
| Публичные точки входа | GuestModel.load_model(), setup_psx(), pose(), play_action(), mouth_transform(), make_first_person(); FPHand.set_pose(); FPViewModel.play(). |
| Зависимости | PLAYER, NPC, TRANSPORT, GRAPHICS — см. [индекс](../MODULES.md) |
| Данные и сохранения | assets/dj_playtest, guests, psx, fp; assets/fp/anims/*.tres; Blender-источники могут быть вне репозитория. |
| Ограничения | Проверять кости, веса, морфы, UV и .import конкретной модели. bake перезаписывает ручные анимации; генератор Blender сбрасывает сцену, запуск только -b. |
| Реализовано в коде | Герой/героиня, NPC, FP-руки с пальцами, предметы, запечённые анимации и кодовый fallback. |
| Известные проблемы / неизвестное | Качество плеч/одежды/лица и материалов требует визуальной проверки; LS-015–017 не закрывать наличием файла. |
| Проверка | visual-tour=pose,grip,actions; FP preview-сцены, сравнение с зеркалом; не запускать bake для просмотра. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
