"""Draws the plan at eye height with the long views in red: build/plan.png. Needs Pillow.
Usage: lune run tools/sweep/measure/plan, then python tools/sweep/measure/plan.py [half width] [middle x] [middle z]"""
import math,sys
from PIL import Image,ImageDraw
H,CX,CZ=([float(a) for a in sys.argv[1:4]]+[450,0,0][len(sys.argv[1:4]):]);S=1100/(2*H)
im=Image.new('RGB',(1100,1100),'white');d=ImageDraw.Draw(im)
px=lambda x,z:((x-CX+H)*S,(z-CZ+H)*S)
lines=[]
def clip(poly,a,b,c):
    out=[]
    for i,p in enumerate(poly):
        q=poly[(i+1)%len(poly)];u=a*p[0]+b*p[1]-c;v=a*q[0]+b*q[1]-c
        if u<=0: out.append(p)
        if u*v<0: t=u/(u-v);out.append((p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t))
    return out
shapes=[]
for row in open('build/plan.csv'):
    f=row.strip().split(',')
    if f[0]=='s':
        x0,z0,x1,z1,*pl=map(float,f[1:]);poly=[(x0,z0),(x1,z0),(x1,z1),(x0,z1)]
        for i in range(0,len(pl),3):
            poly=clip(poly,*pl[i:i+3])
            if not poly:break
        if len(poly)>2: shapes.append(poly)
    else: lines.append(list(map(float,f[1:])))
for x,z,a,L in lines[::3]:
    d.line([px(x,z),px(x+L*math.cos(math.radians(a)),z+L*math.sin(math.radians(a)))],fill=(255,120,120))
for p in shapes: d.polygon([px(*q) for q in p],fill=(30,30,40))
for x in range(-600,601,50):
    for z in range(-600,601,50):
        d.text(px(x,z),f'{x},{z}',fill=(0,0,200))
im.save('build/plan.png');print(len(lines),'long rays of',)
