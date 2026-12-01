# Shops & Economy

Модуль `SHOPS`. Проверено по исходникам 27.11.2026; наличие реализации не означает пройденный игровой тест.

| Раздел | Контракт |
| --- | --- |
| Назначение | Магазины, деньги, запасы и покупки. |
| Основные файлы | [StreetShop](../../scripts/economy/street_shop.gd); [CityRetail](../../scripts/economy/city_retail.gd); [Balance](../../scripts/economy/balance.gd); [KitchenFridge](../../scripts/house/kitchen_fridge.gd) |
| Публичные точки входа | StreetShop.buy(), save_stock(), load_stock(), pay_first_booking(); CityRetail.can_interact(), open(), close(), buy(), owns(); Party.take(). |
| Зависимости | WORLD, PLAYER, UI, STORY, CLUB — см. [индекс](../MODULES.md) |
| Данные и сохранения | user://late_set_supplies.cfg; StreetShop.ITEMS, CityRetail каталоги; Balance. |
| Ограничения | Не вводить второй кошелёк: текущие значения и сохранение проследить через StreetShop/Party. Права клиента на покупки не считать установленными. |
| Реализовано в коде | Расходники, продукты/шоурум, покупки, запасы, разовая выплата. |
| Известные проблемы / неизвестное | Общий кошелёк и владение покупками в кооперативе не определены (LS-005). |
| Проверка | smoke; вручную недостаток денег, покупка, загрузка сохранения, повторная выплата. |

Пути относительно каталога с `project.godot`. Команды выполняются из него. Общая изоляция сохранений и работа с бинарниками описаны в [ARCHITECTURE](../ARCHITECTURE.md); статусы проверок — в [STATUS](../STATUS.md).
