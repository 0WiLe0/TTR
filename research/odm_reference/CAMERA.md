# Камера, тросы, эффекты

## Камера

`CameraTiltHandler.tick` зарегистрирован после ODMTickHandler на END_CLIENT_TICK. previousTilt=currentTilt; цель 0 без игрока, без брони, без attached, либо при двух attached. При одном: A -> -15°, иначе D -> +15°, иначе 0. current += (target-current)*.2 каждый client tick. Это зависимость от кнопки/состояния, не от ускорения или скорости. getCurrentTilt(partialTick)=lerp(previous,current,partialTick).

`GameRendererMixin` инжектируется в HEAD bobHurt; refmap переводит это в `GameRenderer.method_3198`, Yarn `tiltViewWhenHurt`. При abs(tilt)>.01° умножает матрицу на POSITIVE_Z rotationDegrees(tilt). Срабатывает при вызове hurt-bob метода даже без фактического урона. В `GameRenderer.renderWorld` порядок: projection/FOV -> tiltViewWhenHurt (включая модовый roll) -> vanilla view bob, если включён -> nausea transforms -> дальнейший рендер.

Нет собственной смены позиции камеры, yaw/pitch steering, camera lag, пружины, shake или скоростного FOV. Своя камера не следует за целью. Позиция и third-person collision остаются Minecraft; полное исследование Camera.update не проводилось.

Vanilla `AbstractClientPlayerEntity.getFovMultiplier`: flying x1.1; затем множитель `(movementSpeedAttribute/walkSpeed+1)/2`, защита от нулевого walkSpeed/NaN/Inf; bow/spyglass свои эффекты; опция FOV effect scale интерполирует к 1. Фактическая длина velocity УПМ сюда не входит. `GameRenderer.updateFovMultiplier`: приближение .5/tick, clamp [.1,1.5], интерполяция для кадра. Собственный speed-FOV добавлять в точный порт нельзя.

Vanilla bobView использует horizontalSpeed/strideDistance: translation `(sin(phi)*stride*.5,-abs(cos(phi)*stride),0)`, Z roll `sin(phi)*stride*3°`, X tilt `abs(cos(phi-.2)*stride)*5°`, phi=-(horizontalSpeed+(horizontalSpeed-prevHorizontalSpeed)*partialTick)*pi. Это обычный bob, не модовый speed shake.

## Тросы

Источник `HookLineRenderer.renderHookLines`, WorldRenderEvents.BEFORE_DEBUG_RENDER. Отрисовывается только локальный player UUID. Начало = интерполированная playerPos + (+/-cos(yaw)*.3, .6, +/-sin(yaw)*.3). Для физического старта HookPoint применялось Y+.1 — есть разница .5 блока. Текущий yaw не интерполируется. Конечная точка entity не интерполируется отдельно, берётся последнее tick position.

Чёрная непрозрачная линия, RenderLayer lines, requested lineWidth=12 (потом reset=1), depth test и depthMask=true, 30 отрезков. Реальная толщина зависит от backend/shader; 12 не означает гарантированные 12 экранных пикселей.

### Закреплённый трос

На **каждый render callback**, отдельно для каждой стороны:

```
targetBend=clamp_length(-.5*hook.playerVelocity,.1)
smoothedBend=lerp(smoothedBend,targetBend,.15)
s=i/30  # float, i=1..30
point(s)=lerp(start,end,s)
        +(0,-.2*sin(pi*s)*distance/10,0)
        +smoothedBend*sin(pi*s)*distance/10
```

Это sine arch, не катенария. В середине 100-блочного троса sag=2 блока, а максимальный изгиб от скорости=1 блок. Он не реагирует на реальное натяжение (его нет). playerVelocity записана до новых сил текущего ODM tick. smoothedBend обнуляется при неактивном крюке, но не при beginRetract.

### Выстрел/возврат

getCurrentPosition интерполирует tip start->target за 150 ms или target->сохранённая нога за 200 ms. Затем линия дополнительно получает волны. u=normalize(cross(direction,UP)); при length²(u)<.01 fallback cross(direction,X). Для distance<.1 рисуется прямая пара вершин. Иначе:

```
freq = 4*distance/15                           if distance<=65
freq = (4*65/15)/2**ceil((distance-65)/65)      otherwise
point(s)=lerp(start,end,s)+u*sin(s*pi*freq*2)*.3*(1-progress)
```

frequency имеет скачки за 65,130,… блоками; progress возврата уменьшает интенсивность, как и progress выстрела. Последняя точка волнистой линии не обязана совпасть с tip при нецелой freq. Getter может переключить флаг между getCurrentPosition и последующей проверкой состояния; на пограничном кадре ветвь рендера меняется. При release после retraction текущий callback уже вошёл в active branch и может дорисовать один последний кадр.

Сглаживание .15 привязано к числу кадров: половинное время ~4.27 кадров, а не фиксированные миллисекунды. Перенос в dt-сглаживание изменит поведение на разных FPS; нужно явно выбрать режим совместимости.

## Частицы

`ODMTickHandler.spawnBoostParticles`: только attached, B=true и b>.1. Каждый client tick 2 SMOKE, 2 CLOUD, 3 WHITE_ASH. База `playerPos + normalize(v)*(-.5) + (0,.5,0)`, где v уже после сил. Для smoke независимые offsets U(-.15,.15), velocities U(-.025,.025); cloud offsets ±.2, velocities ±.015; ash offsets ±.25, X/Z velocity ±.01, Y=-.01. Количество/размер не масштабируются со скоростью/ускорением, только ориентация от v. При нулевой v нормаль=0. Дальнейшее движение/вид частиц — vanilla particle types, не симулятор газа.

`spawnHookImpactParticles`: вызывается на успешном **блоковом** креплении сразу при выборе точки, ещё до визуального прибытия tip. Если blockState не air: 10 BLOCK particles, offsets ±.2, vx/vz ±.15, vy U(0,.3). Используется state блока попадания. При entity hit этот эффект не вызывается.

## Звуки

`ModSounds`, `ODMSoundManager`, `FadingLoopSound`, assets/sounds.json. Shoot_1/2 чередуются на каждый успешный выстрел, volume/pitch=1/1; block impact=.8/1 сразу, retract=.7/1. Flight loop только при attached, !onGround и horizontalLength(v)>.3 блок/тик (6 блок/с при 20 TPS), volume=.6, pitch=1. Boost loop при B && b>.1, volume=1, pitch=1. Нет pitch scaling по скорости. При отсутствии attached оба loop останавливаются через fade.

FadingLoopSound стартует volume=.01; sound tick добавляет .1 до max либо вычитает .1 до <=.01 и stop. Flight fade-in 6 sound ticks (~.3 с), boost 10 (~.5 с); fade-out зависит от текущей громкости. attenuation NONE, relative=false, XYZ задаются один раз и в tick не следуют за игроком; из-за NONE это не превращается в обычное удаление звука. Повторный запуск заменяет stopping loop. OGG не перенесены в результаты.

## HUD, анимация, тело

`ODMGasHUD`: центр по ширине, Y=height-59, 10 делений ceil(gas/50), clamp 0..10; в creative всегда 500. Индикаторы сторон проверяют active, включая extension/retraction. Warning единственный, wall-clock 1500 ms gas, 1000 ms blade. Скрыт при hideHud и отсутствии брони.

`ODMGearItem.registerControllers`: контроллер 20 transition ticks возвращает CONTINUE без выбора flight animation. Обе ODM animation JSON содержат только 1-секундный idle с пустыми bones. УПМ отрисован GeoArmorRenderer, собственных flight poses/наклона тела/IK в этих классах нет. Клинок — обычный SwordItem. Анимации titan idle/walk/death принадлежат противнику и не задают позу игрока. Стандартные руки, bob и позы Minecraft продолжают работать.
