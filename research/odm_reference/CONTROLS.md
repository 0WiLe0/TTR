# Ввод, прицеливание и крюки

Источники: `DannysAotClient.onInitializeClient`; `ODMTickHandler.register/getPlayerLookTarget/projectileUtil_getEntityHitResult/applyHookMovement`; `HookPoint`; `KeyboardInput.tick`.

| Ввод | Фактическое действие |
|---|---|
| G / keycode 71 | удержание левого крюка; требуется Blade именно в offhand |
| H / keycode 72 | удержание правого крюка; требуется Blade именно в mainhand |
| jumpKey (SPACE по умолчанию) | boost только внутри attached physics, плюс обычный прыжок/creative double-jump |
| leftKey/rightKey (A/D) | vanilla strafe и дополнительно orbit при одном attached-крюке |
| W/S | только стандартный ввод Minecraft; собственной forward/back силы мода нет |
| sprint/sneak | только обычные механизмы Minecraft; отдельного тормоза, сматывания, перезарядки нет |
| мышь | выбирает направление следующего raycast; после крепления камера не меняет цель |

Не обязательно иметь оба клинка для одного крюка: проверки независимы. УПМ обязателен в CHEST. Для нового выстрела нужен газ (creative bypass). Снятие клинка или отсутствие газа при уже active-крюке само по себе не вызывает отпускание в ветке ввода. Проверка полного расхода в applyHookMovement принудительно сматывает оба.

## Каждый клиентский tick

Левая сторона обрабатывается первой, правая второй. Используется isPressed, не wasPressed: при удержании и active=false выстрел повторяется автоматически, в том числе после полного retract. При отпускании active && !isRetracting запускает startRetract, тяга исчезает сразу, не через 200 мс. При удержании active=true повторный raycast не делается. Нельзя перенавести крюк без отпускания и завершения возврата.

Порядок проверок для неактивного крюка: соответствующий клинок -> газ -> raycast -> закрепление. Нет успешного попадания — выстрел/звук не производится. Предупреждение о клинке имеет приоритет перед предупреждением о газе. При G+H левое предупреждение может быть заменено правым, поскольку HUD содержит единственную строку; звуки shoot чередуются глобально для игрока, не привязаны постоянно к стороне.

## Выбор цели

1. Текущие eyePosition=getEyePos и look=getRotationVector; конец=eye+look*250.
2. Broadphase = player AABB.stretch(look*250).expand(1). Фильтр: не spectator, canHit, не сам игрок.
3. Каждая entity AABB расширяется на .3 по всем сторонам. Box.raycast(start,end). Выбирается минимальное squaredDistanceTo, строго `<`, при равенстве сохраняется первый в порядке world query.
4. Если есть entity hit, он немедленно возвращается. Дистанция до блока не сравнивается: entity может победить стену перед ней. Это не рекомендация по дизайну, а порядок найденного кода.
5. Только при отсутствии entity hit вызывается player.raycast(250,0.0f,false). `Entity.raycast` использует getCameraPosVec(tickDelta), getRotationVec(tickDelta), OUTLINE shapes и FluidHandling.NONE. В отличие от entity ray используется tickDelta=0; детали ClientPlayerEntity overrides и предыдущего eye position могут давать различие лучей. Не заменять на collision shape без проверки.
6. MISS -> нет цели. Для entity сохраняются entity и world-axis offset = hitPosition-entity.position. Для блока сохраняется мировая точка, без нормали/BlockPos в HookPoint.

Помощь при прицеливании есть только через entity AABB +.3 и broadphase +1; нет конуса захвата, автопоиска ближайшей стены, трассировки двух лучей по разным бокам, распределения креплений или autoaim по затылку. При одновременном G/H оба берут один look ray, цели обычно совпадают, если между обработками мир не изменился.

## Крюк и время

`setHook`: active=true, extending=true, retracting=false; timestamp=now, position=target, startPosition=исходная нога с +/- .3 бокового смещения и Y+.1. Физической сущности летящего крюка нет.

`getExtensionProgress`: min(1,elapsed/150 ms); при progress>=1 выключает extending. `startRetract`: retracting=true, extending=false, time=now; startPosition становится положением ноги **в момент начала возврата**. `getRetractionProgress`: min(1,elapsed/200 ms), затем release. Возврат визуально направлен в сохранённую точку, не непрерывно обновляемую ногу. getCurrentPosition проверяет retract прежде extend, затем возвращает конечную position.

Сущность обновляется даже при extend/retract; removed entity -> release. Ни поворот entityOffset, ни LOS recheck, ни предел расстояния после крепления не предусмотрены. `setHook` не обнуляет старую hookedEntity; обычно release сделал это ранее, но само API не гарантирует очистки при повторном прямом вызове.

## Одновременные действия

A+D: vanilla sideways=0, но в модовом orbit второе присваивание A перекрывает D; camera также A-first. Два attached-крюка: orbit выключен независимо от A/D, vanilla input остаётся. SPACE: расход газа определяется кнопкой прямо сейчас, а не накопленным b. После отпускания SPACE усиление ещё затухает, но расход уже normal; после повторного нажатия повышенный расход начинается сразу, до полного boost.
