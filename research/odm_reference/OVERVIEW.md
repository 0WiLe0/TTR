# Исследование Advanced ODM Gear: установленный бинарник

Дата: 6 декабря 2026. Объект — **Danny's AoT 1.0.0, Minecraft 1.20.1, Fabric**, JAR 1 401 398 байт. Это не современная ветка 1.21.1. Выводы относятся только к SHA-256 `1336c86e9143709f297293f709a038dc27ac40379ce4cbe025508a85fc16cbbd`.

## Как читать отчёт

**Факт** — обнаружен в байткоде, декомпиляции или ресурсах конкретного JAR. **Вывод** — математическое следствие найденных операций, без измерения траектории. **Рекомендация** — способ будущего переноса. Неизвестные вынесены в [UNKNOWNS.md](UNKNOWNS.md). Подробные ссылки на методы и воспроизводимость — [SOURCES.md](SOURCES.md); все числа — [CONSTANTS.md](CONSTANTS.md).

Главный результат: полёт создаётся прибавлением направленного ускорения к стандартной скорости Minecraft, дополнительным затуханием и боковой тягой. Два закреплённых крюка заменяются одной средней целью и за 2 секунды подавляют поперечную скорость. Физических ограничений длины троса, натяжения, упругости или решения маятника нет. Это подтверждается всем `ODMTickHandler.applyHookMovement` и отсутствием чтения `maxRopeLength` во всех классах.

## Архитектура

| Система | Реализация и роль |
|---|---|
| Общая инициализация | `DannysAot.onInitialize`: регистрация брони, клинка, титана/затылка, звуков и вкладки |
| Клиентская инициализация | `DannysAotClient.onInitializeClient`: клавиши, рендереры, затем регистрация ODM tick, рендера тросов, camera tick, HUD |
| Полёт и прицел | `ODMTickHandler.register`, `applyHookMovement`, `getPlayerLookTarget` |
| Состояние крюка | `HookPoint`: inactive/extending/attached/retracting, цель, сущность, времена |
| Трос | `HookLineRenderer`: BEFORE_DEBUG_RENDER, 30 сегментов, визуальное провисание |
| Камера | `CameraTiltHandler`, `GameRendererMixin`: крен от A/D |
| Газ/прочность | `ODMGearItem`: NBT Gas, максимум 500; расход и повреждение в ODM tick |
| Интерфейс | `ODMGasHUD`: шкала, индикаторы, предупреждения |
| Звук | `ODMSoundManager`, `FadingLoopSound`, `ModSounds` |
| Модели | `ODMGearModel`, `ODMGearItemModel`, соответствующие renderers; GeckoLib |
| Урон от падения | клиентский `FallDamageMixin` |
| Противники | `TitanEntity`, `TitanNapeEntity`, их models/renderers; не вычисляют силы УПМ |

## Зависимости и установленная среда

`fabric.mod.json`: Minecraft `~1.20.1`, Java >=17, Fabric Loader >=0.14.0, Fabric API любой версии, GeckoLib >=4.4.4. Architectury в прямых depends мода отсутствует; он установлен как библиотека из инструкции сайта. Фактически установлен Loader 0.16.14, Fabric API 0.92.13+1.20.1, GeckoLib 4.8.6, Architectury 9.2.14. Fabric API сам требует Loader >=0.16.10.

В общей папке игры есть Forge voicechat, но исследуемый профиль использует собственную папку mods. Исходный JAR не изменён: хеш установленной копии и work/odm.jar совпадает.

## Клиент и сервер

Все карты крюков, boost, momentum, gas counter и dual state статические, по UUID, только в клиентском обработчике. Пользовательских сетевых пакетов/серверного обработчика полёта в JAR нет. Клиент меняет локальную velocity; обычные пакеты перемещения Minecraft передают серверу положение. Расход газа и damage вызываются на клиентской копии ItemStack; надёжная серверная синхронизация этого ресурса здесь не реализована. Нельзя считать локальный газ авторитетным серверным ресурсом. Источники: `ODMTickHandler`, полный инвентарь классов, `ClientPlayerEntity.tick/sendMovementPackets`.

`FallDamageMixin` активен только на клиенте: это не гарантирует отмену серверного урона. Dedicated server не получает карты крюков. Проверки скорости/зависания остаются стандартными (`ServerPlayNetworkHandler.onPlayerMove`, tick). В singleplayer host часть проверок скорости пропускается.

## Исходники и лицензия

Открытый репозиторий именно этого бинарника не найден: contact/authors в manifest пусты; поиск по ODMTickHandler, Danny7 и advanced-odm-gear не дал проверяемого исходного проекта. Выполнена декомпиляция CFR 0.152, восстановлены названия API по Yarn 1.20.1+build.10, исследованы также классы Minecraft 1.20.1.

Обнаружено противоречие: manifest говорит **MIT**, файл `LICENSE_dannys-aot` содержит **CC0 1.0**, актуальная публичная ветка Danny's AOT на CurseForge помечена **All Rights Reserved**. Последняя не доказывает условия старого JAR. Не установлено, что MIT/CC0 относятся ко всем вложенным ресурсам. Для будущей игры предлагается самостоятельно написанная реализация численных правил и собственные визуальные/звуковые ресурсы; исходные модели, текстуры, OGG и код Minecraft в результат не включены. Подробности и источники — SOURCES и GODOT_PORT.

## Связанные сущности и ресурсы

`TitanEntity`: health100, movementSpeed.25, attack15, followRange64, knockbackResistance1, stepHeight2; обычные melee/swim/wander/look goals. Поворот ограничен 4°/tick, head pitch smoothing.1; death40 ticks. `TitanNapeEntity`: невидимая noClip/noGravity сущность .75x.7, позиция server-side parent+(sin(bodyYaw)*.4,5,-cos(bodyYaw)*.4), parent missing после age>20 -> discard. Удар Blade по затылку открывает урон родителю и наносит Float.MAX_VALUE; player-speed multiplier урона не найден. `canHit=true` позволяет крюку выбирать эту сущность; её offset затем обычный world-space HookPoint. Эти классы не добавляют силы игроку. TitanModel ограничивает headYaw ±50°, pitch ±30°, шея использует половину headYaw; это анимация титана, не игрока.

`BladeItem` — iron SwordItem с конструкторными attackDamage3 и attackSpeed-2.4f, без отдельной логики УПМ. ODM chest armor использует diamond material. Ресурсы JAR включают JSON моделей/геометрии/idle анимаций/языка/sounds и текстуры/OGG; полный перечень и хеши в evidence/jar_inventory.json. Конфигурационных файлов полёта/регистрации config API нет, коэффициенты зашиты в классы.
