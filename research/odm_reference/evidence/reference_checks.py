"""Independent arithmetic/unit/branch checks; not Minecraft runtime telemetry."""
import math, json, struct
from pathlib import Path
f32=lambda x:struct.unpack("f",struct.pack("f",x))[0]
checks=[]
def check(name,condition):
    assert condition,name
    checks.append(name)
b=0.0
for _ in range(17):b=min(1.,b+0.058823529411764705)
check("boost reaches clamp after 17 calls",b==1.)
for _ in range(80):b=max(0.,b-.0125)
residual=b
check("80 decay calls are effectively zero but double residual retained",0<=residual<1e-12)
b=max(0.,b-.0125)
check("81st decay call clamps exact zero",b==0)
check("boost orbital O",math.isclose(.08*(1+1.5),.2))
check("boost orbit radial P",math.isclose(.2*1.8,.36))
check("boost dual P",math.isclose(.12*2.4*1.5,.432))
# Algebraic equivalence of original lerp and expanded dual expression, full 3D.
u=(.7,-.3,1.2);d=(0.,.6,.8);F=tuple(.288*x for x in d);q=.43
dot=sum(a*b for a,b in zip(u,d));rad=tuple(max(0,dot)*x for x in d)
a=tuple((.98*x+f)*(1-q)+(.98*r+f)*q for x,r,f in zip(u,rad,F))
b=tuple(.98*((1-q)*x+q*r)+f for x,r,f in zip(u,rad,F))
check("expanded dual equation matches original lerp",max(abs(x-y) for x,y in zip(a,b))<1e-15)
# Godot yaw convention and reflected cross product sign, no Godot dependency.
for angle in (0.,math.pi/2,math.pi):
    gy=math.pi-angle
    check("yaw transform %.6f"%angle,abs(-math.sin(gy)+math.sin(angle))<1e-12 and abs(-math.cos(gy)-math.cos(angle))<1e-12)
check("normal 500 gas lifetime",500*10/20==250)
check("boost discrete depletion interval",math.ceil(500/3)*10/20==83.5)
retention=f32(.91)*.98
v=0.
for _ in range(1000):v=retention*v+.12
check("constant-direction limit is a derived recurrence, not cap",math.isclose(v,.12/(1-retention),rel_tol=1e-12))
check("100 block rope midpoint sag",math.isclose(.2*math.sin(math.pi*.5)*100/10,2.))
r={"kind":"static mathematical verification; no gameplay trace", "passed":len(checks),"checks":checks,"values":{"decay_residual_after_80":residual,"xz_retention":retention,"y_retention":f32(.98)*.98,"ideal_single_horizontal_limit_blocks_per_tick":v,"ideal_single_horizontal_limit_blocks_per_second":v*20,"bend_half_life_frames":math.log(.5)/math.log(.85)}}
Path(__file__).with_name("numerical_checks.json").write_text(json.dumps(r,indent=2),encoding="utf-8")
print(json.dumps(r,indent=2))
