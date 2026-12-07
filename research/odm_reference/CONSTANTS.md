# Константы, формулы, единицы

Все значения относятся к 1.0.0. Основной источник — `ODMTickHandler.applyHookMovement`; время/длины — `HookPoint`, визуальные — `HookLineRenderer`, `CameraTiltHandler`. Vectors double, клавиши/некоторые rendering параметры float. Числа с суффиксом f в vanilla нельзя молча заменить математически точной десятичной дробью.

## Физические и временные параметры

| Параметр | Значение | Размерность / использование |
|---|---:|---|
| Nominal tick rate | 20 | client ticks/s, MinecraftClient.renderTickCounter |
| Reach | 250 | блоки, только выбор новой цели |
| Single base pull | .12 | приращение v на attached tick, блок/тик² |
| Dual pull factor | 2.4 | .288 без boost |
| Dual full-boost pull factor | 1.5 | интерполяция 1+.5*b, итог .432 |
| Base orbit | .08 | боковое приращение v |
| Orbit radial factor | 1.8 | P=O*1.8, .144… .36 |
| Dual orbit factor | .4 | вычисляется, но боковой orbit при dual выключен |
| Full boost orbit factor | 2.5 | 1+1.5*b |
| Full boost single direct factor | 1 | в коде 1+0*b |
| Lift | .05 | добавка по Y только p.y<h.y |
| Lift boost | 1+b | максимум .10 |
| Boost rise | .058823529411764705 | за attached tick, 1/17 |
| Boost decay | .0125 | за attached tick, 1/80 |
| Boost multiplier threshold | b>.01 | строгое сравнение |
| Boost audiovisual threshold | b>.1 && B | строгое сравнение |
| ODM drag | .98 | все XYZ, только applied hook movement |
| Dual->single pull | .3*F | сохраняется .98*storedMomentum |
| Dual easing | min(1,elapsed/2000) | wall ms, без lower clamp |
| Momentum window | 4500 | wall ms |
| Momentum feed | .02*clamp(1-elapsed/4500,0,1)*stored.xz | добавка каждый free-air tick |
| Shoot/retract | 150 / 200 | wall ms; flags меняет renderer getter |
| Leg offset | ±.3 / Y+.1 | блоки, physical start |
| Visible leg offset | ±.3 / Y+.6 | блоки, render start |
| Entity broadphase padding | 1 | блоки, expanded swept player AABB |
| Entity hitbox padding | .3 | блоки, каждое entity AABB |
| Orbit fallback test | normCross.length²<.01 | после normalize |
| Vector normalize epsilon | length<1e-4 -> ZERO | Minecraft Vec3d.normalize |
| Flight loop gate | horizontalLength(v)>.3, airborne | блок/тик, не length² |

## Газ и износ

`ODMGearItem`: Gas NBT integer; missing tag/key ->500, set clamp [0,500]. consume bypass для creative. Нет восстановления/заправки; setGas вызывается только consumeGas. getGas сам не clamp повреждённый вручную NBT, clamp только setter. `ODMTickHandler`: каждые 10 attached calls расход 1 или 3 при нажатом jump, плюс damage(1). Частичная пачка не сбрасывается при отпускании или приземлении; снимаемая броня сбрасывает counter карты. При исчерпании: force retract, b=0, return до записи обновлённого counter.

При 20 TPS непрерывной тяги и исходных 500: normal 500 интервалов =250 с, boost ceil(500/3)=167 интервалов =83.5 с; это арифметика счётчика, без учёта сетевого перезаписывания ItemStack и прочности. Газ не тратится в free-flight/extension/retraction, и не зависит от длины, скорости, массы или величины b. Источник ODMGearItem.getGas/setGas/consumeGas и applyHookMovement.

## Vanilla air и сравнение единиц

| Параметр | Значение | Источник |
|---|---:|---|
| Gravity normal / Slow Falling | .08 / .01 | LivingEntity.travel |
| Air horizontal drag | .91f | LivingEntity.travel |
| Vertical drag | .98f | LivingEntity.travel |
| Input attenuation | .98f | LivingEntity.tickMovement, sideways/forward |
| Air input speed | .02f / sprint .025999999f | PlayerEntity.getOffGroundSpeed |
| Tiny velocity zero | abs(component)<.003 | LivingEntity.tickMovement |
| Input zero threshold | length²<1e-7 | Entity.movementInputToVelocity |
| Ground speed factor | .21600002f/slipperiness³ | LivingEntity.getMovementSpeed(float) |
| Ground drag | slipperiness*.91f | LivingEntity.travel |
| Combined hooked xz retention | .98*float32(.91) | около .8918000257 |
| Combined hooked y retention | .98*float32(.98) | около .9604000187 |
| .12 delta-v in per-second units | 2.4 единицы/с за 50 ms при s=1 | вывод vG=20*vMC |
| .08 gravity interpretation | 32 единицы/с² при s=1 | вывод, до drag; не готовая Godot gravity |

## Визуальные параметры

Camera roll target ±15°, smoothing .2/client tick, lerp previous->current по partialTick, apply threshold abs>.01°. Rope 30 segments, sag=.2*sin(pi*s)*distance/10, bend target=-.5*velocity clamp .1, bend smoothing .15/frame. Волна amplitude=.3*(1-progress), freq=4*distance/15 до 65 блоков, затем (4*65/15)/2^ceil((distance-65)/65). Short line threshold distance<.1. Requested lineWidth12, потом1. Чёрный RGBA (0,0,0,255).

Flight loop max volume .6, boost1; pitch1; fade .1/sound tick, initial .01. Shoot1/2 volume1; blockImpact .8; retract .7. HUD bars10, filled=ceil(gas/50), Y=height-59; gasWarning1500 ms, noBlade1000 ms, filledColor13937277, empty0x555555, bracket0xFFFFFF. Все particle ranges приведены в CAMERA.

## Неиспользуемое и вводящее в заблуждение

`BASE_PULL_SPEED`, и другие static final численные поля дублируют inlined literals Java; фактическое выражение важнее имени. `BOOST_PULL_MULTIPLIER=1.0` не означает +100%: выражение 1+0*b. `DUAL_HOOK_BOOST_PULL_MULTIPLIER=1.5` реализовано как 1+.5*b. `maxRopeLength` не используется для движения. Автоматический список объявленных констант и всех численных литералов по файлу/строке сохранён в evidence/constant_index.md; это индекс, не утверждение, что каждый literal является физической настройкой.
