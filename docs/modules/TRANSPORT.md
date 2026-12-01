# Transport & Rooftop

Модуль `TRANSPORT`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Игровой грузовик, груз, трафик и башня. |
| Основные файлы | [RooftopDelivery](../../scripts/transport/rooftop_delivery.gd); [PickupCabin](../../scripts/transport/pickup_cabin.gd); [CityTrafficCar](../../scripts/transport/city_traffic_car.gd); [SkylineTower](../../scripts/transport/skyline_tower.gd) |
| Публичные точки входа | RooftopDelivery.interact(), request_seat(), change_seat(), release_peer(), place_held(), network_state(), apply_network_state(); SkylineTower.toggle_soundcheck(). |
| Зависимости | WORLD, PLAYER, MODELS, DJ, MULTIPLAYER — см. [индекс](../MODULES.md) |
| Данные и сохранения | assets/city/traffic, assets/venue; места/груз и транспортный snapshot в памяти. |
| Ограничения | Четыре места, два слота груза; водитель хост в сетевом режиме. Фоновая машина не равна управляемому транспорту. |
| Реализовано в коде | Кабина/камера, поездка, пассажиры, кузов/груз, башня/крыша, визуал водителей и двигатель. |
| Известные проблемы / неизвестное | LS-019 — слышимость транспорта требует проверки. Поздний вход и освобождение мест требуют многопроцессного прогона. |
| Проверка | smoke общего проекта; вручную 4 места, выход у стены, груз после поездки, хост/клиент. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
