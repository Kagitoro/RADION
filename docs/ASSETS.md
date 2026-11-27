# Карта ресурсов

Реестр сгруппирован по месту использования. Файлы .import описывают параметры импорта, .godot содержит генерируемый кэш. Аддон addons/lowpoly_import включён в project.godot. Перед переимпортом персонажа проверяйте настройки конкретного GLB, скелет, материалы и морфы.

| Использование | Где искать | Привязка или происхождение |
| --- | --- | --- |
| Дом, отделка | assets/house.glb, assets/house, assets/kitchen, assets/bathroom, assets/entrance, assets/studio | home.tscn и скрипты отделки |
| Герой и девушка | assets/dj_playtest/DJ_Game.glb, assets/dj_playtest/Iris_Game.glb | Выбор в GuestModel.setup_psx. Исходные рабочие Blender-файлы могут находиться вне игрового проекта |
| Другие гости и гардероб | assets/guests, assets/psx | Credits.txt и Additional model credits.txt в guests, LICENSE.txt в psx |
| Город, грузовик и площадки | assets/city, assets/club, assets/night, assets/venue | Для городских моделей есть assets/city/credits.txt. Для мебели и еды — отдельные License.txt |
| Контроллер и руки | assets/dj, assets/fp | В dj находятся в том числе текстуры лицевой панели и джога FLX4 |
| Музыка и звуки | assets/party, assets/audio, assets/sfx, assets/story | Music credits.txt и House music credits.txt в party, Credits.txt в sfx, лицензия и авторство в audio/footsteps |
| Интерфейс и графика | ui/theme.tres, assets/fonts, assets/fx | Тема подключена через project.godot, экранные и предметные шейдеры находятся в fx |

Личные треки игрока из папки ноутбука не входят автоматически в комплект поставки. Наличие отдельных credits не подтверждает права на весь каталог. Для нового ресурса фиксируйте точный путь, источник, автора, лицензию и место использования.
