"""Share of the ground between two radii that the low western sun reaches. Needs numpy.
Usage: lune run tools/sweep/measure/export, then python tools/sweep/measure/sun.py 103 163"""
import numpy as np,sys
P=np.loadtxt('build/sweep.csv',delimiter=',',dtype=np.float32);r0=float(sys.argv[1]);r1=float(sys.argv[2])
P=P[P[:,20]>.5];h=P[:,12:15]/2;R=P[:,3:12].reshape(-1,3,3)
sun=np.array([-np.cos(np.radians(21)),np.sin(np.radians(21)),0])
xs=np.arange(-r1,r1,6);pts=[(x,z) for x in xs for z in xs if r0<np.hypot(x,z)<r1]
n=0
for x,z in pts:
    o=np.array([x,28.6,z]);d=P[:,:3]-o
    q=(d[:,2]**2<(np.linalg.norm(h,axis=1)+1)**2)&(d[:,0]<60)
    A=R[q];c=-np.einsum('nji,nj->ni',A,d[q]);v=np.einsum('nji,j->ni',A,sun);H=h[q]
    with np.errstate(all='ignore'):
        a=(-H-c)/v;b=(H-c)/v
    lo=np.minimum(a,b).max(1);hi=np.maximum(a,b).min(1)
    n+=not np.any((hi>lo)&(hi>.05)&(lo>.05))
print('sun',n/len(pts))
