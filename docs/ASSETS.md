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

Точные источники записей выдоха после пива, позывов и попадания жидкости на пол, авторы, лицензии и границы фрагментов приведены в [assets/sfx/Credits.txt](../assets/sfx/Credits.txt).

## Комплектная музыка и звуки DJ · LS-007

Проверка 01.12.2026. В таблице перечислены все MP3 и WAV в `assets/party/`. Для определения использования сверены ссылки в исходниках, для происхождения — оба файла credits, история Git и доступные карточки издателей. Для записей MacLeod теги файлов связывают локальные MP3 с указанными ISRC. Побайтового сравнения загрузок с FMA не проводилось.

| Файл в `assets/party/` | Использование | Автор и источник | Лицензия и статус |
| --- | --- | --- | --- |
| `Move Your Body.mp3` | Домашний плейлист | Hotham, [Move Your Body на FMA](https://freemusicarchive.org/music/hotham/single/move-your-body-dance-house/) | CC BY 4.0, указана на карточке |
| `DJ Dance.mp3` | Дом, клуб и фон Skyline | Play House, [DJ Dance на FMA](https://freemusicarchive.org/music/play-house/single/dj-dance/) | CC0 1.0, указана на карточке |
| `Take You Higher.mp3` | Домашний плейлист | 1000 Handz, [карточка трека](https://freemusicarchive.org/music/1000-handz/cc-by-free-to-use-dancehouse-instrumentals/take-you-higher/) и [альбом FMA](https://freemusicarchive.org/music/1000-handz/cc-by-free-to-use-dancehouse-instrumentals) | Альбом подтверждает CC BY и просит указать 1000 Handz.com. Версия 4.0 указана в локальном House music credits.txt. Индивидуальная карточка вернула HTTP 403, версия по ней не перепроверена |
| `Club Seamus.mp3` | Файл в дереве ресурсов, игровой ссылки не найдено | Kevin MacLeod, [Incompetech, USUAN1800012](https://remote.incompetech.com/music/royalty-free/index.html?Search=Search&isrc=USUAN1800012) | CC BY 4.0, указана на карточке. Запись отсутствует в локальном Music credits.txt |
| `EDM Detection Mode.mp3` | Файл в дереве ресурсов, игровой ссылки не найдено | Kevin MacLeod, [Incompetech, USUAN1500026](https://remote.incompetech.com/music/royalty-free/index.html?Search=Search&isrc=USUAN1500026) | CC BY 4.0, указана на карточке и в Music credits.txt |
| `Ethernight Club.mp3` | Файл в дереве ресурсов, игровой ссылки не найдено | Kevin MacLeod, [Incompetech, USUAN2100002](https://incompetech.com/music/royalty-free/index.html?Search=Search&isrc=USUAN2100002) | CC BY 4.0, указана на карточке |
| `Exit the Premises.mp3` | Файл в дереве ресурсов, игровой ссылки не найдено | Kevin MacLeod, [Incompetech, USUAN1500029](https://incompetech.com/music/royalty-free/index.html?Search=Search&isrc=USUAN1500029) | CC BY 4.0, указана на карточке и в Music credits.txt |
| `breaks.wav`, `chill.wav`, `house.wav` | Файлы в дереве ресурсов, игровых ссылок не найдено | Источник и автор неизвестны | **Лицензия неизвестна. Исключить из выпуска до подтверждения прав** |
| `stage_clap.mp3` | Звук сценического жеста в StageGestures | Источник и автор неизвестны. История Git фиксирует добавление файла без сведений о правах | **Лицензия неизвестна. Блокирует выпуск этого звука до подтверждения прав или замены** |

Для файлов под [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) сохранить в поставке атрибуцию, ссылки на источники и лицензии и указать изменения записи, если они были внесены. Для `DJ Dance.mp3` сохранить ссылку на источник и [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Состав экспортной сборки и наличие в ней credits в этом аудите не проверялись.

## Отделка машин

Кресла, приборная панель, руль, консоль и обшивка дверей в [наборе салона](../assets/city/cabin/) построены для Late Set [скриптом Blender](../tools/blender/build_cabin_trim.py). Основой для кузова Кира служит Utility pickup от 3DAssets.dev, CC0 1.0. В этой версии изменены крылья, капот, оптика и посадка осей. [Исходные кредиты кузова](../assets/city/credits.txt).

У городских моделей hatchback и SUV от tevy.dev, CC0 1.0, удалены грани кузова непосредственно под прозрачными стёклами. Материалы, колёсные узлы и импортные UID сохранены. [Источники моделей трафика](../assets/city/traffic/SOURCE.txt).

Кир в кирпичной куртке — отдельный прототип для Late Set, созданный в Blender по выбранному концепту. Новая геометрия и палитра находятся в [Kir.blend](../art/character-prototypes/kir/Kir.blend), проверочный экспорт — в [Kir.glb](../art/character-prototypes/kir/import-check/Kir.glb). Источник скелета и клипов — игровой DJ_Game. Кадры и параметры проверки перечислены в [MODELS](modules/MODELS.md).

[Версия Кира на полном риге](../art/character-prototypes/kir/rigged-d662/Kir_rigged.blend) использует модель и PBR-текстуры из предоставленного d662892a2763a8f28bc1e44921342175.glb. Геометрия кистей и основной скелет происходят из авторского DJ_Game.blend. Источники движений и результаты проверки описаны в [MODELS](modules/MODELS.md).
