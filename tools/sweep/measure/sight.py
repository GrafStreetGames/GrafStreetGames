"""Long views on the curved city: share of level lines of sight over 300 studs. Slow. Needs numpy.
Usage: lune run tools/sweep/measure/export, then python tools/sweep/measure/sight.py"""
import numpy as np
P=np.loadtxt('build/sweep.csv',delimiter=',',dtype=np.float32); solid=P[:,20]>.5
reach=np.einsum('nij,nj->ni',np.abs(P[:,3:12].reshape(-1,3,3)),P[:,12:15]/2)
top,bot=P[:,1]+reach[:,1],P[:,1]-reach[:,1]
C=2;n=690
def closed(lo,hi):
    g=np.zeros((n,n),bool)
    cell=lambda x,z:(int(n/2+z/C),int(n/2+x/C))
    for i in np.nonzero(solid&(top>lo+.05)&(bot<hi-.05))[0]:
        a=cell(P[i,0]-reach[i,0]+.6,P[i,2]-reach[i,2]+.6);b=cell(P[i,0]+reach[i,0]-.6,P[i,2]+reach[i,2]-.6)
        ya,xa=max(a[0],0),max(a[1],0)
        if min(abs(P[i,3]),abs(P[i,5]))<1e-3 or abs(P[i,7])<.99: g[ya:b[0]+1,xa:b[1]+1]=True;continue
        zz,xx=np.mgrid[ya:min(b[0]+1,n),xa:min(b[1]+1,n)]
        wx,wz=(xx+.5-n/2)*C-P[i,0],(zz+.5-n/2)*C-P[i,2]
        u,v=wx*P[i,3]+wz*P[i,9],wx*P[i,5]+wz*P[i,11]
        g[ya:b[0]+1,xa:b[1]+1]|=(np.abs(u)<max(P[i,12]/2,1.2))&(np.abs(v)<max(P[i,14]/2,1.2))
    return g
zz,xx=np.mgrid[0:n,0:n];R=np.hypot((xx+.5-n/2),(zz+.5-n/2))*C
def rays(eye,mask,label,k=3000):
    w=closed(eye-.4,eye+.4)|(R>650)
    sp=np.argwhere(mask&~w);rng=np.random.default_rng(2);sp=sp[rng.choice(len(sp),min(k,len(sp)),replace=False)]
    t=np.radians(np.arange(0,360,5));s=np.arange(1,420)
    out=[];src=[]
    for y,x in sp:
        yy=(y+np.outer(np.sin(t),s)).astype(int).clip(0,n-1);xc=(x+np.outer(np.cos(t),s)).astype(int).clip(0,n-1)
        L=np.argmax(w[yy,xc],1)*C;out.append(L)
        for q in np.nonzero(L>300)[0]:src.append(((x-n/2)*C,(y-n/2)*C,int(np.degrees(t[q])),L[q]))
    o=np.concatenate(out);print(f'{label} eye {eye}: median {np.median(o):.0f} p90 {np.percentile(o,90):.0f} p99 {np.percentile(o,99):.0f} max {o.max()} over300 {100*(o>300).mean():.2f}% spots with one {100*np.mean([l.max()>300 for l in out]):.0f}%')
    # where
    if src:
        a=np.array(src);ex=a[:,0]+a[:,3]*np.cos(np.radians(a[:,2]));ez=a[:,1]+a[:,3]*np.sin(np.radians(a[:,2]))
        E=np.stack([np.round(ex/40)*40,np.round(ez/40)*40],1);u,c=np.unique(E,axis=0,return_counts=True)
        print('   ends:',[(int(u[k][0]),int(u[k][1]),int(c[k])) for k in np.argsort(-c)[:14]])
        a=np.array(src);H,_,_=np.histogram2d(a[:,0],a[:,1],bins=[np.arange(-650,651,100)]*2)
        for f in np.argsort(-H.ravel())[:6]:
            i,j=divmod(f,13);m=(np.abs(a[:,0]-(-600+100*i))<50)&(np.abs(a[:,1]-(-600+100*j))<50)
            if m.sum():print('   ',-600+100*i,-600+100*j,int(m.sum()),'dirs',np.bincount((a[m,2]//30).astype(int),minlength=12))
rays(33.5,(R>84)&(R<165),'promenade');rays(33.5,(R>165)&(R<640),'streets',5000)
rays(41.5,(R>86)&(R<104),'crescent top');rays(47.5,(R>165)&(R<200),'ring floor 42')
