# План самостоятельного воспроизведения в Godot

Статус: **план, не реализованный порт и не обещание идентичности**. Игра Godot не изменялась. Ни моделей, ни текстур, ни звуков, ни декомпилированного Minecraft-кода сюда не включено. Формулы ниже — вывод из PHYSICS и самостоятельная спецификация интерфейсов.

## Сначала зафиксировать эталон

Эталон — конкретный 1.0.0 SHA-256 из OVERVIEW, normal survival-style movement, creative flight выключен, 20 client TPS, фиксируемые FPS, обычный воздух, без эффектов. Creative для бессмертия/газа можно использовать лишь с flying=false. Нужны логируемые p, velocity до/после vanilla, до/после ODM, input, ready flags, boost, momentum, gasCounter, q и wall-time/render события. Сейчас численная телеметрия реального полёта не собрана; выводы статические.

Сценарии: один крюк без input; A, D и A+D; SPACE press/release; два разных якоря; dual->single; dual->none->single; release 4.5 с; цель ниже/выше; вертикальная цель; стена; entity за стеной; газ заканчивается; снимание брони; 30/60/144 FPS и длинный кадр; pause/resume. Позиции креплений и начальные v должны быть одинаковы. Сравнивать каждый tick, не только общий вид.

## Единицы и координаты

Рекомендация: 1 блок = 1 единица Godot. Оба мира Y-up. Можно сохранить численные world XYZ без отражения: тогда направление Minecraft yaw=0 (+Z) соответствует +Z Godot, хотя Camera3D по умолчанию смотрит -Z. Для этого повернуть камеру/конвертировать yaw, а не зеркалить физические векторы. Удобное отображение yaw для forward `(-sin(yaw),0,cos(yaw))`: Godot camera rotation.y = pi - Minecraft yaw в радианах, если локальная камера смотрит -Z. Для pitch Godot rotation.x = -Minecraft pitch в радианах. Проверить знаки на yaw=0,90,180 и pitch. Не выводить handedness только из слов «forward».

Если выбран mapping S(x,y,z)=(x,y,-z), он отражающий: `(S a) cross (S b) = -S(a cross b)`. Поэтому орбитальную ось вычислять как `S(cross_MC(d,UP))`, а не автоматически `cross_Godot(Sd,UP)`: иначе A/D поменяются местами. Без отражения cross сохраняется. Точки, скорость, entity offset и камера должны использовать один mapping.

При коэффициенте масштаба s: pG=s*S(pMC), vG=20*s*S(vMC) в единицах/с. Приращение vMC .12 соответствует **скачку** vG на 2.4*s каждый 50 ms; эквивалентное постоянное ускорение 48*s единиц/с² только как размерностная интерпретация. Gravity .08 -> 32*s единиц/с² до drag, lift .05 -> 20*s, orbit .08 -> 32*s. Это не разрешение заменить дискретный цикл continuous integration. `move_and_slide` ожидает скорость в единицах/с и сам учитывает timestep; передача блок/тик туда уменьшит скорость в 20 раз. [Godot CharacterBody3D](https://docs.godotengine.org/en/stable/classes/class_characterbody3d.html).

## Частота и порядок

Для совместимости держать состояние v в блок/тик и обновлять **весь** логический цикл (vanilla movement + ODM) на 20 Гц. Рендер интерполирует прошлую и текущую позицию. Допустимо accumulator при движке 60/120 Гц, но не выполнять .98 и .12 на каждом engine tick: это другая система. Default physics Godot 60 Гц; задавать режим явно. [Godot physics interpolation](https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/physics_interpolation_introduction.html).

Нельзя сначала добавить ODM и затем move в том же logical tick: в оригинале новые силы идут после move. При 20 Гц pipeline:

```
input snapshot
MC thresholds and input acceleration
vanilla collision-limited displacement from v
vanilla post-move gravity and drag
ODM tick, including transition override / momentum injection
camera tick
# следующий logical tick передвигает по полученной v
```

Для render-mutated hook flags предусмотрены два **явных** режима. Compatibility: сохранять wall timestamps и менять flags при визуальном callback, как оригинал, с записанной последовательностью frame/tick событий. Deterministic redesign: завершать timers в simulation step, использовать монотонный simulation clock — это исправление дефекта, а не точная копия. Его нельзя молча включить в эталон. Аналогично .15 bend/frame: использовать оригинальный frame factor для сравнения на одинаковых FPS. При осознанном dt-нормализованном улучшении `alpha=1-(1-.15)^(dt*referenceFPS)` фиксировать это как отклонение.

## Коллизии: главная преграда идентичности

CharacterBody3D сам не испытывает gravity: она задаётся кодом. Его move_and_slide, safe_margin, floor snapping, slope classification и capsule collision не соответствуют Minecraft автоматически. У Minecraft AABB игрока, voxel shapes, Y-first clipping, затем порядок горизонтальных осей по относительной величине перемещения, варианты step-up. См. Entity.move/adjustMovementForCollisions. Для standing player эталонный AABB ~.6x1.8, но crouch/swim меняют позу; размеры надо брать из PlayerEntity POSE_DIMENSIONS, а не считать константой всех состояний.

Рекомендация для точности: отдельный `McCollisionAdapter` с AABB/voxel sweeps и тем же выбором шага и осей; полученное displacement применять к Node3D/kinematic shell. Простое move_and_slide — только альтернативный режим с измеренным отклонением, не эквивалентный порт. Сохранять: компоненты, обнулённые контактом; onGround только при vertical collision вниз; блоковые onEntityLand/velocity multipliers; следующий ODM может снова добавить тягу в стену или восстановить storedMomentum. Не добавлять bounce, wallrun, rope collision или friction поверх эталона.

## Самостоятельная структура

| Компонент | Ответственность |
|---|---|
| ReferenceState | v в блок/тик, оба HookState, boost/momentum, timestamps и counters |
| McMovementStep | ввод .98, yaw acceleration, gravity/drag/creative/status branches |
| McCollisionAdapter | clipping, steps, ground/block effects |
| OdmInputAndAim | независимые стороны, entity-first ray, expanded entity boxes, block outline ray |
| OdmVelocityStep | точные ветви PHYSICS/PSEUDOCODE; никаких физических joints |
| RopeVisual | sine sag, wave, frame smoothing; getter side effects только в compatibility режиме |
| CameraVisual | tick roll .2, frame interpolation; стандартный FOV отдельно |
| ResourceAndFeedback | gas counter/NBT-аналог, предупреждения, собственные звуки и particles |

Ядро OdmVelocityStep стоит написать заново из опубликованных здесь уравнений. На вход подаётся уже вычисленная vanilla velocity; на выход — новая velocity и состояние. Не использовать RigidBody forces, pendulum constraints, центростремительное ускорение или автоматическое натяжение: их нет в объекте исследования. Для нормализации сохранить ZERO при length<1e-4. При необходимости воспроизведения Java double использовать 64-битные scalar расчёты; точность Vector3 зависит от сборки Godot, поэтому bit-exact equality не обещается. Часть vanilla параметров float, а модовые — double; не округлять все к одной точности.

## Сетевая модель и ресурсы

Original — локальная физика с vanilla movement packets. У Godot можно отдельно реализовать авторитетный сервер с тем же tick алгоритмом и prediction/reconciliation, но это новая архитектура, её поведение в correction frames не равно исходной. Сначала однопользовательский trace-parity. Клиентский баг расхода газа, неработающая серверная защита от падения и stale state должны быть явными переключателями совместимости, не замаскированными «улучшениями».

Лицензия бинарника противоречива (MIT в manifest / CC0 внутри / ARR у текущей другой ветки). Нельзя утверждать, что весь пакет разрешён к копированию. План использует самостоятельный код по исследованным алгоритмам; для коммерческой публикации исходного кода/ассетов нужно установить применимые условия и права автора. Собственные модели, текстуры, эффекты, аудио; не включать клиент Minecraft, декомпиляты или сторонние ресурсы в Godot build. Это практическое ограничение текущего исследования, не юридическое заключение.

## Критерий готовности следующего этапа

При равных anchor/input/timing сравнивать p/v на каждом tick и branch flags, с отдельно заявленным epsilon для floating point. Вначале tests чистого algebra kernel, затем vanilla воздушная ветвь, затем raycast и transitions, затем collision fixtures, затем render cadence. Графический похожий полёт без совпадения этих данных не является подтверждением точного переноса.
