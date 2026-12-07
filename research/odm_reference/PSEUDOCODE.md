# Псевдокод полного жизненного цикла

Это описание обнаруженных операций, не новая физика. Обозначения: ready(h)=h.active && !h.extending && !h.retracting; нормализация и float-пороги как в Minecraft. Подробные численные правила — PHYSICS. Источники указаны у блоков.

## Внешний цикл Minecraft и Fabric

```
render_tick_counter(20TPS) -> 0 или несколько client_tick
for each client_tick:
    MinecraftClient.tick:
        обработка vanilla input/UI
        GameRenderer.tick / world.tickEntities, если соответствующие vanilla условия разрешают
        ClientPlayerEntity.tick:
            super.tick -> tickMovement -> travel -> Entity.move
            # движение позиции, столкновения, gravity/drag уже произошли
            sendMovementPackets()   # до новых сил ODM
        другие vanilla tick системы / world / particles / sound по их условиям
    Fabric MinecraftClientMixin @RETURN -> END_CLIENT_TICK:
        ODM_tick()                 # зарегистрирован раньше camera_tick
        camera_tick()
render frame:
    vanilla projection/FOV
    tiltViewWhenHurt: модовый roll в HEAD, затем vanilla hurt transforms
    optional vanilla view bob, прочие transforms
    world rendering -> BEFORE_DEBUG_RENDER -> render_ropes()
    HUD callback -> gas / warning
```

Порядок вложенных vanilla систем сокращён: здесь зафиксированы зависимости, важные для ODM, а не приведён весь MinecraftClient.tick. Источники: `MinecraftClient.tick`, `ClientPlayerEntity.tick`, `LivingEntity.travel`, Fabric `MinecraftClientMixin`, `ClientTickEvents`, `DannysAotClient.onInitializeClient`.

## ODM_tick — lambda в ODMTickHandler.register

```
if player is null: return  # карты не очищаются
if chest.item != ODM_GEAR:
    remove left,right,boost,momentum,gasCounter,wasDual,dualStart for UUID
    remove lastHookTime
    stopAllSounds
    return

left=leftHooks.computeIfAbsent(UUID,HookPoint)
right=rightHooks.computeIfAbsent(UUID,HookPoint)
left.updateEntityPosition(); right.updateEntityPosition()
wasHooked=ready(left)||ready(right)
left.playerVelocity=player.velocity; right.playerVelocity=player.velocity
leftLeg=p+(cos(yaw)*.3,.1,sin(yaw)*.3)
rightLeg=p+(-cos(yaw)*.3,.1,-sin(yaw)*.3)
hasLeftBlade = offhand.item == BLADE
hasRightBlade = mainhand.item == BLADE
hasGas=creative || gear.Gas>0  # отсутствующий Gas означает 500

for side in [left,right]:  # фактически две одинаковые ветви, left сначала
    if key(side).isPressed:
        if !hasCorrespondingBlade:
            if !hook.active: showWarning(no blade)
        elif !hasGas:
            if !hook.active: showWarning(no gas)
        elif !hook.active:
            hit=findTarget250()  # entity-first, затем block raycast
            if hit != null && hit != MISS:
                play alternating shootSound; toggle sound side
                if hit is EntityHit:
                    hook.setHookOnEntity(hit.pos,leg,hit.entity)
                else:
                    hook.setHook(hit.pos,leg)
                    play blockImpact and spawnBlockParticles now
                hook.maxRopeLength=distance(leg,hit.pos) # далее не читается
    elif hook.active && !hook.retracting:
        play retract sound
        hook.startRetract(leg)

isHooked=ready(left)||ready(right)
if isHooked:
    applyHookMovement()
    lastHookTime=wallNow()  # даже если внутри apply закончился газ и был return
else:
    if wasHooked: lastHookTime=wallNow()
    fadeOut flightSound and boostSound

if onGround:
    boost=0
    remove momentum,lastHookTime

if !isHooked && !onGround && lastHookTime exists:
    elapsed=wallNow()-lastHookTime
    if elapsed<4500ms && momentum exists:
        weight=clamp(1-elapsed/4500,0,1)
        velocity += (.02*weight*momentum.x,0,.02*weight*momentum.z)
```

wasHooked взят после updateEntityPosition: если та отпустила removed entity, отдельное обнаружение перехода может быть пропущено, хотя прежний lastHookTime обычно ещё есть. isHooked — локальная переменная до apply; принудительный retract при газе не пересчитывает её в том же tick.

## applyHookMovement

```
choose h: midpoint if both ready; else ready side; else reset dual state and return
previousDual=map.get(false)
justReleasedOne=previousDual && !dual
if !previousDual && dual: dualStart=wallNow()
elif !dual: remove dualStart
q=dual && dualStart exists ? min(1,(wallNow()-dualStart)/2000ms) : 0
wasDual=dual
p=player.pos
d=mc_normalize(h-p)
B=jumpKey.pressed; A=leftKey.pressed; D=rightKey.pressed
orbit=(A||D)&&!dual
b= B ? min(1,oldB+1/17) : max(0,oldB-1/80)
store b
counter=gasCounter.get(0)+1
if counter>=10:
    counter=0
    consumeGas(B?3:1)  # bypass creative
    gear.damage(1,player,breakChestCallback)
    if !hasGas:
        warningGas
        forceRetract left,right at current legs, with retract sounds
        stop flight/boost sounds
        boost=0
        return  # gasCounter не получает 0 в этой ветви
store gasCounter=counter

O=.08*(dual?.4:1)
if b>.01: O*=1+1.5*b
if orbit: P=1.8*O
else:
    P=.12
    if dual:
        P*=2.4
        if b>.01: P*=1+.5*b
    elif b>.01: P*=1+0*b
L=.05*(b>.01 ? 1+b : 1)
F=d*P
if p.y<h.y: F+=(0,L,0)
T=ZERO
if orbit:
    r=mc_normalize(cross(d,UP))
    if length_squared(r)<.01: r=mc_normalize(cross(d,X))
    if D:T=r*O
    if A:T=-r*O
u=player.velocity
if justReleasedOne:
    v=.98*momentum.get(u)+.3*F+T
elif dual:
    normal=.98*u+F
    direct=.98*d*max(0,dot(u,d))+F
    v=lerp(normal,direct,q)
else: v=.98*u+F+T
momentum=v
player.velocity=v
if !onGround && horizontal_length(v)>.3: playFlightLoop else stopFlightLoop
if B && b>.1: playBoostLoop; spawnBoostParticles else stopBoostLoop
```

## HookPoint и кадр

```
setHook(target,start):
    position=target;startPosition=start
    active=true;extending=true;retracting=false;shootTime=wallNow()
setHookOnEntity(...):
    same assignment; hookedEntity=entity;entityOffset=target-entity.pos
updateEntityPosition:
    if entity != null:
        if entity.removed: release()
        else: position=entity.pos+entityOffset
startRetract(leg):
    retracting=true;extending=false;retractTime=wallNow();startPosition=leg
release:
    active=false;extending=false;retracting=false
    playerVelocity=ZERO;maxRopeLength=0;entity=null;entityOffset=ZERO
    # position/startPosition/timestamps не обнуляются

getCurrentPosition:
    if retracting:
        t=min(1,(wallNow()-retractTime)/200)
        if t>=1:release()
        return lerp(position,startPosition,t)
    if extending:
        t=min(1,(wallNow()-shootTime)/150)
        if t>=1:extending=false
        return lerp(startPosition,position,t)
    return position

render_ropes:
    for each side if active:
        tip=getCurrentPosition()  # имеет side effect состояния
        bend=lerp(bend,clamp_length(-.5*playerVelocity,.1),.15)
        if extending: draw_wave(extensionProgress())
        elif retracting: draw_wave(retractionProgress())
        else: draw_sine_sag_curve(bend)
    else: bend=ZERO
```

Все state mutating getters зависят от wall clock без нижнего clamp. Таймерная регрессия возможна при переводе системных часов. Кадр и физический тик нельзя безоговорочно переставлять.
