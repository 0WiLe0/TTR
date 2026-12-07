# Индекс констант и численных литералов

Декомпилят CFR, intermediary names; строки относительно work/decompiled. Не содержит ресурсов игры.

## Объявленные static final

| Файл:строка | Объявление |
|---|---|
| daot/CameraTiltHandler.java:28 | `private static final float MAX_TILT = 15.0f;` |
| daot/CameraTiltHandler.java:29 | `private static final float TILT_SPEED = 0.2f;` |
| daot/DannysAot.java:57 | `public static final String MOD_ID = "dannys-aot";` |
| daot/DannysAot.java:61 | `public static final class_1299<TitanEntity> TITAN = class_1299.class_1300.method_5903(TitanEntity::new, (class_1311)class_1311.field_6302).method_17687(0.75f, 5.7f).method_5905("titan");` |
| daot/DannysAot.java:62 | `public static final class_1299<TitanNapeEntity> TITAN_NAPE = class_1299.class_1300.method_5903(TitanNapeEntity::new, (class_1311)class_1311.field_17715).method_17687(0.75f, 0.7f).method_5901().method_5905("titan_nape");` |
| daot/HookLineRenderer.java:39 | `private static final int SEGMENTS = 30;` |
| daot/HookLineRenderer.java:40 | `private static final double BASE_SAG = 0.2;` |
| daot/HookLineRenderer.java:41 | `private static final double VELOCITY_BEND_FACTOR = 0.5;` |
| daot/HookLineRenderer.java:42 | `private static final double MAX_BEND = 0.1;` |
| daot/HookLineRenderer.java:43 | `private static final double REFERENCE_DISTANCE = 15.0;` |
| daot/HookLineRenderer.java:44 | `private static final double ZIGZAG_AMPLITUDE = 0.3;` |
| daot/HookLineRenderer.java:45 | `private static final int ZIGZAG_FREQUENCY = 4;` |
| daot/HookLineRenderer.java:46 | `private static final double MAX_NORMAL_DISTANCE = 65.0;` |
| daot/HookLineRenderer.java:49 | `private static final double SMOOTHING_FACTOR = 0.15;` |
| daot/HookPoint.java:25 | `public static final long SHOOT_DURATION = 150L;` |
| daot/HookPoint.java:26 | `public static final long RETRACT_DURATION = 200L;` |
| daot/ModSounds.java:18 | `public static final class_3414 GAS_BOOST = ModSounds.register("gas_boost");` |
| daot/ModSounds.java:19 | `public static final class_3414 HOOK_SHOOT_1 = ModSounds.register("hook_shoot_1");` |
| daot/ModSounds.java:20 | `public static final class_3414 HOOK_SHOOT_2 = ModSounds.register("hook_shoot_2");` |
| daot/ModSounds.java:21 | `public static final class_3414 HOOK_IMPACT = ModSounds.register("hook_impact");` |
| daot/ModSounds.java:22 | `public static final class_3414 HOOK_RETRACT = ModSounds.register("hook_retract");` |
| daot/ModSounds.java:23 | `public static final class_3414 ODM_FLIGHT = ModSounds.register("odm_flight");` |
| daot/ODMGasHUD.java:43 | `private static final String BAR_LEFT = "\u2282";` |
| daot/ODMGasHUD.java:44 | `private static final String BAR_RIGHT = "\u2283";` |
| daot/ODMGasHUD.java:45 | `private static final String BAR_FILLED = "\u039e";` |
| daot/ODMGasHUD.java:46 | `private static final String LEFT_HOOK_INDICATOR = "\u22d8 ";` |
| daot/ODMGasHUD.java:47 | `private static final String RIGHT_HOOK_INDICATOR = " \u22d9";` |
| daot/ODMGasHUD.java:48 | `private static final int GAS_FILLED_COLOR = 13937277;` |
| daot/ODMGasHUD.java:49 | `private static final int GAS_EMPTY_COLOR = 0x555555;` |
| daot/ODMGasHUD.java:50 | `private static final int BRACKET_COLOR = 0xFFFFFF;` |
| daot/ODMGearItem.java:54 | `public static final int MAX_GAS = 500;` |
| daot/ODMGearItem.java:55 | `private static final String GAS_KEY = "Gas";` |
| daot/ODMSoundManager.java:30 | `private static final float GAS_BOOST_FADE_IN_SPEED = 0.1f;` |
| daot/ODMSoundManager.java:31 | `private static final float GAS_BOOST_FADE_OUT_SPEED = 0.1f;` |
| daot/ODMSoundManager.java:32 | `private static final float FLIGHT_FADE_IN_SPEED = 0.1f;` |
| daot/ODMSoundManager.java:33 | `private static final float FLIGHT_FADE_OUT_SPEED = 0.1f;` |
| daot/ODMTickHandler.java:79 | `private static final long DUAL_HOOK_EASE_TIME = 2000L;` |
| daot/ODMTickHandler.java:80 | `private static final int GAS_TICK_INTERVAL = 10;` |
| daot/ODMTickHandler.java:81 | `private static final int GAS_CONSUMPTION_NORMAL = 1;` |
| daot/ODMTickHandler.java:82 | `private static final int GAS_CONSUMPTION_BOOST = 3;` |
| daot/ODMTickHandler.java:83 | `private static final double BASE_PULL_SPEED = 0.12;` |
| daot/ODMTickHandler.java:84 | `private static final double DUAL_HOOK_PULL_MULTIPLIER = 2.4;` |
| daot/ODMTickHandler.java:85 | `private static final double DUAL_HOOK_BOOST_PULL_MULTIPLIER = 1.5;` |
| daot/ODMTickHandler.java:86 | `private static final double ORBIT_PULL_MULTIPLIER = 1.8;` |
| daot/ODMTickHandler.java:87 | `private static final double BASE_ORBIT_SPEED = 0.08;` |
| daot/ODMTickHandler.java:88 | `private static final double DUAL_HOOK_ORBIT_MULTIPLIER = 0.4;` |
| daot/ODMTickHandler.java:89 | `private static final double UPWARD_LIFT = 0.05;` |
| daot/ODMTickHandler.java:90 | `private static final double BOOST_PULL_MULTIPLIER = 1.0;` |
| daot/ODMTickHandler.java:91 | `private static final double BOOST_ORBIT_MULTIPLIER = 2.5;` |
| daot/ODMTickHandler.java:92 | `private static final double BOOST_RAMP_RATE = 0.058823529411764705;` |
| daot/ODMTickHandler.java:93 | `private static final double BOOST_DECAY_RATE = 0.0125;` |
| daot/ODMTickHandler.java:94 | `private static final double MAX_HOOK_DISTANCE = 250.0;` |
| daot/ODMTickHandler.java:95 | `private static final long MOMENTUM_PRESERVE_TIME = 4500L;` |
| daot/ODMTickHandler.java:96 | `private static final double FLIGHT_SOUND_VELOCITY_THRESHOLD = 0.3;` |
| daot/TitanEntity.java:75 | `private static final int DEATH_ANIMATION_TICKS = 40;` |
| daot/TitanEntity.java:76 | `private static final float MAX_TURN_SPEED = 4.0f;` |
| daot/TitanEntity.java:77 | `private static final double NAPE_HEIGHT_OFFSET = 5.0;` |
| daot/TitanEntity.java:78 | `private static final double NAPE_BACK_OFFSET = 0.5;` |
| daot/TitanEntity.java:84 | `private static final float HEAD_PITCH_SMOOTH_SPEED = 0.1f;` |
| daot/TitanNapeEntity.java:40 | `private static final double NAPE_OFFSET_BACK = 0.4;` |
| daot/TitanNapeEntity.java:41 | `private static final double NAPE_HEIGHT_OFFSET = 5.0;` |

## Численные литералы по строкам

Включены также AI, HUD, rendering и обычные индексы/нули; значения не приписаны физике автоматически.

| Файл:строка | Литералы |
|---|---|
| daot/BladeItem.java:20 | `3`, `2.4f` |
| daot/CameraTiltHandler.java:26 | `0.0f` |
| daot/CameraTiltHandler.java:27 | `0.0f` |
| daot/CameraTiltHandler.java:28 | `15.0f` |
| daot/CameraTiltHandler.java:29 | `0.2f` |
| daot/CameraTiltHandler.java:40 | `0.0f`, `0.2f` |
| daot/CameraTiltHandler.java:44 | `0.0f`, `0.2f` |
| daot/CameraTiltHandler.java:53 | `0.0f`, `0.2f` |
| daot/CameraTiltHandler.java:57 | `0.0f`, `0.2f` |
| daot/CameraTiltHandler.java:60 | `0.0f` |
| daot/CameraTiltHandler.java:62 | `15.0f` |
| daot/CameraTiltHandler.java:64 | `15.0f` |
| daot/CameraTiltHandler.java:66 | `0.2f` |
| daot/DannysAot.java:61 | `0.75f`, `5.7f` |
| daot/DannysAot.java:62 | `0.75f`, `0.7f` |
| daot/DannysAot.java:63 | `9127187`, `13468991` |
| daot/DannysAotClient.java:74 | `71` |
| daot/DannysAotClient.java:75 | `72` |
| daot/FadingLoopSound.java:34 | `0` |
| daot/FadingLoopSound.java:35 | `0.01f` |
| daot/FadingLoopSound.java:50 | `0.01f` |
| daot/FadingLoopSound.java:51 | `0.0f` |
| daot/HookLineRenderer.java:39 | `30` |
| daot/HookLineRenderer.java:40 | `0.2` |
| daot/HookLineRenderer.java:41 | `0.5` |
| daot/HookLineRenderer.java:42 | `0.1` |
| daot/HookLineRenderer.java:43 | `15.0` |
| daot/HookLineRenderer.java:44 | `0.3` |
| daot/HookLineRenderer.java:45 | `4` |
| daot/HookLineRenderer.java:46 | `65.0` |
| daot/HookLineRenderer.java:49 | `0.15` |
| daot/HookLineRenderer.java:68 | `12.0f` |
| daot/HookLineRenderer.java:73 | `0.3` |
| daot/HookLineRenderer.java:74 | `0.6` |
| daot/HookLineRenderer.java:75 | `0.6` |
| daot/HookLineRenderer.java:103 | `1.0f` |
| daot/HookLineRenderer.java:108 | `0.5` |
| daot/HookLineRenderer.java:110 | `0.1` |
| daot/HookLineRenderer.java:111 | `0.1` |
| daot/HookLineRenderer.java:113 | `0.15` |
| daot/HookLineRenderer.java:125 | `0.1` |
| daot/HookLineRenderer.java:126 | `0`, `0`, `0`, `255`, `0.0f`, `1.0f`, `0.0f` |
| daot/HookLineRenderer.java:127 | `0`, `0`, `0`, `255`, `0.0f`, `1.0f`, `0.0f` |
| daot/HookLineRenderer.java:132 | `0.0`, `1.0`, `0.0` |
| daot/HookLineRenderer.java:133 | `0.01` |
| daot/HookLineRenderer.java:134 | `1.0`, `0.0`, `0.0` |
| daot/HookLineRenderer.java:137 | `65.0` |
| daot/HookLineRenderer.java:138 | `4.0`, `15.0` |
| daot/HookLineRenderer.java:140 | `17.333333333333332` |
| daot/HookLineRenderer.java:141 | `65.0`, `65.0` |
| daot/HookLineRenderer.java:142 | `2.0` |
| daot/HookLineRenderer.java:144 | `1`, `30` |
| daot/HookLineRenderer.java:145 | `30.0f` |
| daot/HookLineRenderer.java:147 | `2.0` |
| daot/HookLineRenderer.java:148 | `0.3` |
| daot/HookLineRenderer.java:149 | `1.0` |
| daot/HookLineRenderer.java:152 | `0`, `0`, `0`, `255`, `0.0f`, `1.0f`, `0.0f` |
| daot/HookLineRenderer.java:153 | `0`, `0`, `0`, `255`, `0.0f`, `1.0f`, `0.0f` |
| daot/HookLineRenderer.java:167 | `1`, `30` |
| daot/HookLineRenderer.java:168 | `30.0f` |
| daot/HookLineRenderer.java:170 | `0.2`, `10.0` |
| daot/HookLineRenderer.java:172 | `10.0` |
| daot/HookLineRenderer.java:173 | `0.0`, `0.0` |
| daot/HookLineRenderer.java:174 | `0`, `0`, `0`, `255`, `0.0f`, `1.0f`, `0.0f` |
| daot/HookLineRenderer.java:175 | `0`, `0`, `0`, `255`, `0.0f`, `1.0f`, `0.0f` |
| daot/HookPoint.java:22 | `0.0` |
| daot/HookPoint.java:25 | `150L` |
| daot/HookPoint.java:26 | `200L` |
| daot/HookPoint.java:68 | `0.0` |
| daot/HookPoint.java:79 | `1.0f` |
| daot/HookPoint.java:82 | `1.0f`, `150.0f` |
| daot/HookPoint.java:83 | `1.0f` |
| daot/HookPoint.java:91 | `0.0f` |
| daot/HookPoint.java:94 | `1.0f`, `200.0f` |
| daot/HookPoint.java:95 | `1.0f` |
| daot/mixin/GameRendererMixin.java:34 | `0.01f` |
| daot/ODMGasHUD.java:42 | `0L` |
| daot/ODMGasHUD.java:48 | `13937277` |
| daot/ODMGasHUD.java:49 | `0x555555` |
| daot/ODMGasHUD.java:50 | `0xFFFFFF` |
| daot/ODMGasHUD.java:65 | `500` |
| daot/ODMGasHUD.java:82 | `59` |
| daot/ODMGasHUD.java:88 | `2` |
| daot/ODMGasHUD.java:90 | `0xFF5555` |
| daot/ODMGasHUD.java:94 | `10` |
| daot/ODMGasHUD.java:95 | `50.0` |
| daot/ODMGasHUD.java:96 | `0` |
| daot/ODMGasHUD.java:98 | `0xFFFFFF` |
| daot/ODMGasHUD.java:99 | `0` |
| daot/ODMGasHUD.java:100 | `13937277`, `0x555555` |
| daot/ODMGasHUD.java:103 | `0xFFFFFF` |
| daot/ODMGasHUD.java:105 | `2` |
| daot/ODMGasHUD.java:107 | `0xFFFFFF` |
| daot/ODMGasHUD.java:111 | `0xFFFFFF` |
| daot/ODMGasHUD.java:115 | `0xFFFFFF` |
| daot/ODMGasHUD.java:125 | `1500` |
| daot/ODMGasHUD.java:129 | `1000` |
| daot/ODMGasHUD.java:133 | `1000` |
| daot/ODMGearItem.java:54 | `500` |
| daot/ODMGearItem.java:77 | `500` |
| daot/ODMGearItem.java:81 | `0`, `500` |
| daot/ODMGearItem.java:90 | `0` |
| daot/ODMGearItem.java:101 | `0` |
| daot/ODMGearItem.java:105 | `20` |
| daot/ODMGearItem.java:114 | `250`, `100` |
| daot/ODMSoundManager.java:30 | `0.1f` |
| daot/ODMSoundManager.java:31 | `0.1f` |
| daot/ODMSoundManager.java:32 | `0.1f` |
| daot/ODMSoundManager.java:33 | `0.1f` |
| daot/ODMSoundManager.java:45 | `1.0f`, `1.0f`, `0.1f`, `0.1f` |
| daot/ODMSoundManager.java:67 | `0.6f`, `1.0f`, `0.1f`, `0.1f` |
| daot/ODMTickHandler.java:79 | `2000L` |
| daot/ODMTickHandler.java:80 | `10` |
| daot/ODMTickHandler.java:81 | `1` |
| daot/ODMTickHandler.java:82 | `3` |
| daot/ODMTickHandler.java:83 | `0.12` |
| daot/ODMTickHandler.java:84 | `2.4` |
| daot/ODMTickHandler.java:85 | `1.5` |
| daot/ODMTickHandler.java:86 | `1.8` |
| daot/ODMTickHandler.java:87 | `0.08` |
| daot/ODMTickHandler.java:88 | `0.4` |
| daot/ODMTickHandler.java:89 | `0.05` |
| daot/ODMTickHandler.java:90 | `1.0` |
| daot/ODMTickHandler.java:91 | `2.5` |
| daot/ODMTickHandler.java:92 | `0.058823529411764705` |
| daot/ODMTickHandler.java:93 | `0.0125` |
| daot/ODMTickHandler.java:94 | `250.0` |
| daot/ODMTickHandler.java:95 | `4500L` |
| daot/ODMTickHandler.java:96 | `0.3` |
| daot/ODMTickHandler.java:127 | `0.3` |
| daot/ODMTickHandler.java:129 | `0.1` |
| daot/ODMTickHandler.java:130 | `0.1` |
| daot/ODMTickHandler.java:147 | `1.0f`, `1.0f` |
| daot/ODMTickHandler.java:154 | `0.8f`, `1.0f` |
| daot/ODMTickHandler.java:160 | `0.7f`, `1.0f` |
| daot/ODMTickHandler.java:175 | `1.0f`, `1.0f` |
| daot/ODMTickHandler.java:182 | `0.8f`, `1.0f` |
| daot/ODMTickHandler.java:188 | `0.7f`, `1.0f` |
| daot/ODMTickHandler.java:203 | `0.0` |
| daot/ODMTickHandler.java:207 | `4500L` |
| daot/ODMTickHandler.java:209 | `1.0`, `4500.0` |
| daot/ODMTickHandler.java:210 | `0.0`, `1.0` |
| daot/ODMTickHandler.java:211 | `0.02`, `0.02` |
| daot/ODMTickHandler.java:222 | `250.0` |
| daot/ODMTickHandler.java:226 | `1.0` |
| daot/ODMTickHandler.java:230 | `0.0f` |
| daot/ODMTickHandler.java:244 | `0.3` |
| daot/ODMTickHandler.java:266 | `0.5` |
| daot/ODMTickHandler.java:286 | `0.0` |
| daot/ODMTickHandler.java:289 | `1.0`, `2000.0` |
| daot/ODMTickHandler.java:299 | `0.0` |
| daot/ODMTickHandler.java:300 | `1.0`, `0.058823529411764705`, `0.0`, `0.0125` |
| daot/ODMTickHandler.java:303 | `0`, `1` |
| daot/ODMTickHandler.java:304 | `10` |
| daot/ODMTickHandler.java:305 | `0` |
| daot/ODMTickHandler.java:306 | `3`, `1` |
| daot/ODMTickHandler.java:308 | `1` |
| daot/ODMTickHandler.java:312 | `0.0` |
| daot/ODMTickHandler.java:317 | `0.08` |
| daot/ODMTickHandler.java:319 | `0.4` |
| daot/ODMTickHandler.java:321 | `0.01` |
| daot/ODMTickHandler.java:322 | `1.0`, `1.5` |
| daot/ODMTickHandler.java:325 | `1.8` |
| daot/ODMTickHandler.java:327 | `0.12` |
| daot/ODMTickHandler.java:329 | `2.4` |
| daot/ODMTickHandler.java:330 | `0.01` |
| daot/ODMTickHandler.java:331 | `1.0`, `0.5` |
| daot/ODMTickHandler.java:334 | `0.01` |
| daot/ODMTickHandler.java:335 | `1.0`, `0.0` |
| daot/ODMTickHandler.java:338 | `0.05` |
| daot/ODMTickHandler.java:339 | `0.01` |
| daot/ODMTickHandler.java:340 | `1.0` |
| daot/ODMTickHandler.java:345 | `0.0`, `0.0` |
| daot/ODMTickHandler.java:349 | `0.0`, `1.0`, `0.0` |
| daot/ODMTickHandler.java:350 | `0.01` |
| daot/ODMTickHandler.java:351 | `1.0`, `0.0`, `0.0` |
| daot/ODMTickHandler.java:360 | `0.98` |
| daot/ODMTickHandler.java:363 | `0.3` |
| daot/ODMTickHandler.java:367 | `0.0` |
| daot/ODMTickHandler.java:375 | `0.3` |
| daot/ODMTickHandler.java:380 | `0.1` |
| daot/ODMTickHandler.java:401 | `1.0` |
| daot/ODMTickHandler.java:402 | `0`, `2` |
| daot/ODMTickHandler.java:403 | `0.5`, `0.3` |
| daot/ODMTickHandler.java:404 | `0.5`, `0.3` |
| daot/ODMTickHandler.java:405 | `0.5`, `0.3` |
| daot/ODMTickHandler.java:406 | `0.5` |
| daot/ODMTickHandler.java:407 | `0.5` |
| daot/ODMTickHandler.java:408 | `0.5` |
| daot/ODMTickHandler.java:409 | `0.5`, `0.05` |
| daot/ODMTickHandler.java:410 | `0.5`, `0.05` |
| daot/ODMTickHandler.java:411 | `0.5`, `0.05` |
| daot/ODMTickHandler.java:414 | `0`, `2` |
| daot/ODMTickHandler.java:415 | `0.5`, `0.4` |
| daot/ODMTickHandler.java:416 | `0.5`, `0.4` |
| daot/ODMTickHandler.java:417 | `0.5`, `0.4` |
| daot/ODMTickHandler.java:418 | `0.5` |
| daot/ODMTickHandler.java:419 | `0.5` |
| daot/ODMTickHandler.java:420 | `0.5` |
| daot/ODMTickHandler.java:421 | `0.5`, `0.03` |
| daot/ODMTickHandler.java:422 | `0.5`, `0.03` |
| daot/ODMTickHandler.java:423 | `0.5`, `0.03` |
| daot/ODMTickHandler.java:426 | `0`, `3` |
| daot/ODMTickHandler.java:427 | `0.5`, `0.5` |
| daot/ODMTickHandler.java:428 | `0.5`, `0.5` |
| daot/ODMTickHandler.java:429 | `0.5`, `0.5` |
| daot/ODMTickHandler.java:430 | `0.5` |
| daot/ODMTickHandler.java:431 | `0.5` |
| daot/ODMTickHandler.java:432 | `0.5` |
| daot/ODMTickHandler.java:433 | `0.5`, `0.02` |
| daot/ODMTickHandler.java:434 | `0.01` |
| daot/ODMTickHandler.java:435 | `0.5`, `0.02` |
| daot/ODMTickHandler.java:450 | `0`, `10` |
| daot/ODMTickHandler.java:451 | `0.5`, `0.4` |
| daot/ODMTickHandler.java:452 | `0.5`, `0.4` |
| daot/ODMTickHandler.java:453 | `0.5`, `0.4` |
| daot/ODMTickHandler.java:454 | `0.5`, `0.3` |
| daot/ODMTickHandler.java:455 | `0.3` |
| daot/ODMTickHandler.java:456 | `0.5`, `0.3` |
| daot/ODMTickHandler.java:474 | `0.3` |
| daot/ODMTickHandler.java:476 | `0.1` |
| daot/ODMTickHandler.java:477 | `0.1` |
| daot/ODMTickHandler.java:479 | `0.7f`, `1.0f` |
| daot/ODMTickHandler.java:483 | `0.7f`, `1.0f` |
| daot/TitanEntity.java:75 | `40` |
| daot/TitanEntity.java:76 | `4.0f` |
| daot/TitanEntity.java:77 | `5.0` |
| daot/TitanEntity.java:78 | `0.5` |
| daot/TitanEntity.java:83 | `0.0f` |
| daot/TitanEntity.java:84 | `0.1f` |
| daot/TitanEntity.java:91 | `2.0f` |
| daot/TitanEntity.java:95 | `100.0`, `0.25`, `15.0`, `64.0`, `1.0` |
| daot/TitanEntity.java:99 | `0` |
| daot/TitanEntity.java:100 | `1`, `1.0` |
| daot/TitanEntity.java:101 | `2`, `0.8` |
| daot/TitanEntity.java:102 | `3`, `16.0f` |
| daot/TitanEntity.java:103 | `4` |
| daot/TitanEntity.java:104 | `1`, `0` |
| daot/TitanEntity.java:105 | `2` |
| daot/TitanEntity.java:112 | `5.0` |
| daot/TitanEntity.java:135 | `4.0f` |
| daot/TitanEntity.java:136 | `4.0f` |
| daot/TitanEntity.java:146 | `0.1f` |
| daot/TitanEntity.java:155 | `40` |
| daot/TitanEntity.java:156 | `60` |
| daot/TitanEntity.java:162 | `4` |
| daot/TitanEntity.java:166 | `4` |
| daot/TitanEntity.java:187 | `10` |
| daot/TitanEntity.java:188 | `0` |
| daot/TitanEntity.java:192 | `0.0f` |
| daot/TitanEntity.java:204 | `0.0f` |
| daot/TitanModel.java:55 | `50.0f`, `50.0f` |
| daot/TitanModel.java:56 | `30.0f`, `30.0f` |
| daot/TitanModel.java:57 | `180` |
| daot/TitanModel.java:58 | `180` |
| daot/TitanModel.java:62 | `50.0f`, `50.0f` |
| daot/TitanModel.java:63 | `0.5f`, `180` |
| daot/TitanNapeEntity.java:40 | `0.4` |
| daot/TitanNapeEntity.java:41 | `5.0` |
| daot/TitanNapeEntity.java:51 | `1.0`, `0.0` |
| daot/TitanNapeEntity.java:87 | `20` |
| daot/TitanNapeEntity.java:93 | `0.4` |
| daot/TitanNapeEntity.java:94 | `0.4` |
| daot/TitanNapeEntity.java:95 | `5.0` |
| daot/TitanRenderer.java:31 | `0.0f` |
