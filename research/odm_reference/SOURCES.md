# Источники и воспроизводимость

## Локальный первичный объект

Исследован `dannys-aot-1.0.0.jar` из `%APPDATA%/.minecraft/versions/Advanced-ODM-Gear-Fabric-1.20.1/mods/`. Копия `work/odm.jar`, 1 401 398 байт, SHA-256 `1336c86e9143709f297293f709a038dc27ac40379ce4cbe025508a85fc16cbbd`. Оригинал не изменён. Распакованные модели/текстуры/OGG оставлены только в рабочей папке исследования и не включены в выдаваемый пакет.

Извлечённые metadata и полный per-entry SHA-256/size — [evidence/jar_inventory.json](evidence/jar_inventory.json). [Manifest](evidence/fabric.mod.json), [вложенный LICENSE](evidence/LICENSE_dannys-aot), [клиентские mixins](evidence/dannys-aot.client.mixins.json), [refmap](evidence/client-dannys-aot-refmap.json). Эти файлы позволяют проверить версии, endpoints и противоречие MIT/CC0 без запуска.

Все 24 top-level CFR Java-файла доступны в рабочей папке `work/decompiled/daot/` (сохраняют intermediary имена). Подготовленная `work/named/daot/` — **текстовая аннотация имён API**, не компилируемый исходный проект: полные packages и унаследованные методы местами требуют descriptor-aware разрешения. Полноценный remap применён к копиям vanilla Minecraft, но текстовую аннотацию мода не следует выдавать за исходники автора.

[Индекс методов и строк](evidence/method_index.md) указывает точные методы и строки CFR-файлов; [индекс чисел](evidence/constant_index.md) — константы и inline literals. Основные доказательные места:

| Вывод | Класс / метод / файл |
|---|---|
| Полная физика и ветви | `daot.ODMTickHandler.applyHookMovement` |
| Порядок side input, gas gate, reset, free momentum | `daot.ODMTickHandler.register`, END_CLIENT_TICK lambda |
| Raycast и entity priority | `getPlayerLookTarget`, `projectileUtil_getEntityHitResult` того же класса |
| Render-dependent attachment | `HookPoint.getExtensionProgress/getRetractionProgress/getCurrentPosition`; `HookLineRenderer.renderHookLines` |
| Нет физического ограничения длины | все references `maxRopeLength`: ODMTickHandler присваивает, HookPoint объявляет/reset |
| Gas default/clamp/creative | `ODMGearItem.getGas/setGas/consumeGas/hasGas` |
| Отсутствие заправки | все references setGas: declaration + consumeGas |
| Клавиши и порядок callbacks | `DannysAotClient.onInitializeClient` |
| Крен | `CameraTiltHandler.tick/getCurrentTilt`, `mixin.GameRendererMixin.applyODMGearTilt` |
| Sag, bend, wave | `HookLineRenderer.smoothBend/renderCurvedLine/renderZigzagLine` |
| Sounds | `ODMSoundManager`, `FadingLoopSound.method_16896` (tick), `ModSounds`, `assets/dannys-aot/sounds.json` |
| HUD | `ODMGasHUD.register/renderGasBar/showWarning` |
| Нет flight animation игрока | `ODMGearItem.registerControllers`, `ODMGearModel`, `ODMGearRenderer`, оба `assets/dannys-aot/animations/odmgear*.json` |
| Client-only fall protection | `mixin.FallDamageMixin.preventFallDamageWithODM`, mixin config/refmap |
| Нет действующего server ExampleMixin | класс пуст, common mixins=[] |

## Vanilla и библиотеки

Копия `%APPDATA%/.minecraft/versions/1.20.1/1.20.1.jar`. Названия восстановлены последовательно official->intermediary->Yarn named. Локальные результаты `work/vanilla/` не распространяются с отчётом.

- `LivingEntity.tickMovement`, `travel`, `applyMovementInput`, `applyClimbingSpeed`, `getMovementSpeed(float)`, `applyFluidMovingSpeed`: input, collision order, gravity, drag, среды.
- `PlayerEntity.travel/getOffGroundSpeed/adjustMovementForSneaking`: creative/sprint/ledge branches.
- `Entity.updateVelocity/movementInputToVelocity/move/adjustMovementForCollisions/raycast`: yaw transform, collision clipping, block target shapes.
- `ClientPlayerEntity.tick/tickMovement/sendMovementPackets`: keyboard, обычная movement network, очередность.
- `MinecraftClient.tick`, `RenderTickCounter.beginRenderTick`: тики и вызов world.
- `Vec3d.normalize`, `Box.raycast`: векторные граничные условия и entity intersection.
- `AbstractClientPlayerEntity.getFovMultiplier`, `GameRenderer.updateFovMultiplier/getFov/renderWorld/bobView`: стандартный FOV и camera pipeline.
- `ServerPlayNetworkHandler.onPlayerMove/tick`: speed/floating validation. Это отдельные проверки, не hard cap в физике мода.
- Fabric API из установленного `fabric-api-0.92.13+1.20.1.jar`, nested `fabric-lifecycle-events-v1-0.92.13.jar`: `MinecraftClientMixin` inject RETURN tick и `ClientTickEvents` iteration order. Nested rendering module использует WorldRenderEvents.

## Инструменты и процедура

CFR 0.152, JDK21 javap, Tiny Remapper 0.10.4, Python3.12. Выполнялось только на копиях:

```
java -jar cfr.jar odm.jar --outputdir decompiled --silent true
javap -c -p -constants -classpath odm.jar daot.ODMTickHandler daot.HookPoint ...
java -jar remapper.jar 1.20.1.jar minecraft-intermediary.jar intermediary.tiny official intermediary
java -jar remapper.jar minecraft-intermediary.jar minecraft-named.jar yarn.tiny intermediary named
java -jar cfr.jar minecraft-named.jar --jarfilter <selected classes> --outputdir vanilla
```

Bytecode dump `work/odm-bytecode.txt` использован для проверки ветвей/констант, сохранён локально. CFR сообщает missing external classes при декомпиляции мода без полного compile classpath; алгоритм проверен bytecode, неизвестные API разрешены mappings. Godot kernel не создавался. Собственные алгебраические проверки — evidence/reference_checks.py и numerical_checks.json; они проверяют математические следствия, не заменяют runtime traces.

## Внешние первичные источники

- [Исходная страница выбранного мода](https://minecraft-inside.ru/mods/189736-advanced-odm-gear.html), [загруженный файл 1.20.1](https://minecraft-inside.ru/download/456137/). Страница — источник выбора файла, не доказательство формул.
- [CFR и описание использования](https://www.benf.org/other/cfr/), [JAR CFR 0.152](https://www.benf.org/other/cfr/cfr-0.152.jar).
- [Yarn 1.20.1+build.10](https://maven.fabricmc.net/net/fabricmc/yarn/1.20.1+build.10/yarn-1.20.1+build.10-v2.jar), [intermediary 1.20.1](https://maven.fabricmc.net/net/fabricmc/intermediary/1.20.1/intermediary-1.20.1-v2.jar), [Tiny Remapper 0.10.4](https://maven.fabricmc.net/net/fabricmc/tiny-remapper/0.10.4/tiny-remapper-0.10.4-fat.jar).
- [Текущий авторский проект Danny's AOT](https://www.curseforge.com/minecraft/mc-mods/dannys-aot): новая ветка 1.21.1, ARR. Это не подтверждённый исходник/лицензия старого исследованного JAR.
- [Godot CharacterBody3D](https://docs.godotengine.org/en/stable/classes/class_characterbody3d.html): скриптовое движение, velocity в секунду, особенности move_and_slide.
- [Godot physics interpolation](https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/physics_interpolation_introduction.html): независимость physics ticks и render frames, default60 Hz.

Проверено 6 декабря 2026. Поиск GitHub по `ODMTickHandler`, Danny7/aot, advanced-odm-gear не дал подтверждённого репозитория этого JAR; отрицательный поиск не доказательство его отсутствия. Доступ к старому CurseForge slug advanced-odm-gear через web tool завершился ошибкой; это ограничение явно сохранено.

## Лицензия: установленные факты

`fabric.mod.json.license="MIT"`; файл `LICENSE_dannys-aot` буквально содержит CC0 1.0 Universal. Полного текста MIT с правообладателем для кода в JAR не найдено. Актуальная страница другого релиза заявляет ARR. Не установлено, какой маркер имеет приоритет и кому принадлежат конкретные ресурсы; автоматическое заключение о разрешённом копировании не сделано. Отчёт и собственный псевдокод описывают алгоритмы; перенос ассетов и распространение декомпилированного кода не входят в результат.
