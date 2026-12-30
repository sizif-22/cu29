import numpy as np, cairo, math, sys
from multiprocessing import Pool
W,H=1920,1080
SS=float(sys.argv[2]) if len(sys.argv)>2 else 1.0     # geometry samples per pixel
CX,CY,U=980,560,232                                      # screen centre of the figure, pixels per unit
A=np.array; F=np.float32
yaw=math.radians(-24); cy,sy=math.cos(yaw),math.sin(yaw)
def cap(p,a,b,ra,rb):
    a=A(a,F);b=A(b,F);ba=b-a;pa=p-a;h=np.clip((pa@ba)/(ba@ba),0,1); return np.linalg.norm(pa-h[:,None]*ba,axis=1)-(ra+(rb-ra)*h),h
def box(p,c,b,r,tilt=0):
    q=p-A(c,F)
    if tilt: c_,s_=math.cos(tilt),math.sin(tilt); q=np.stack([q[:,0],q[:,1]*c_-q[:,2]*s_,q[:,1]*s_+q[:,2]*c_],1)
    q=np.abs(q)-A(b,F)+r; return np.linalg.norm(np.maximum(q,0),axis=1)+np.minimum(q.max(1),0)-r
def ell(p,c,r): q=(p-A(c,F))/A(r,F); k=np.linalg.norm(q,axis=1); return (k-1)*min(r)
def tor(p,c,R,r,tilt=0):
    q=p-A(c,F); c_,s_=math.cos(tilt),math.sin(tilt); y=q[:,1]*c_-q[:,2]*s_; z=q[:,1]*s_+q[:,2]*c_
    return np.hypot(np.hypot(q[:,0],z)-R,y)-r
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b+(a-b)*h-k*h*(1-h)
def pleat(h,lo,hi,n,amp): w=np.clip((h-lo)/.12,0,1)*np.clip((hi-h)/.12,0,1); return amp*w*np.sin(h*n)
HEAD=A([0.02,1.0,.12],F)
def scene(p):
    out=[]                                               # (distance, material): 0 suit 1 visor 2 hard white 3 dark fittings
    t,h=cap(p,(0,.32,0),(0,-.62,.02),.50,.47); suit=t+pleat(h,.55,1.02,46,.012)
    hard=[]
    for s in (-1,1):
        sh,el,wr=(s*.56,.26,.02),(s*.98,-.36,.22),(s*.45,-.46,.86)
        a,h=cap(p,sh,el,.255,.215); a=a+pleat(h,.45,1.1,40,.014)
        b,h=cap(p,el,wr,.215,.165); b=b+pleat(h,-.1,.45,40,.013)
        suit=smin(suit,smin(a,b,.06),.07)
        hip,kn,an=(s*.30,-.74,.05),(s*1.20,-1.0,.52),(s*-.02,-1.2,.98)
        a,h=cap(p,hip,kn,.32,.27); a=a+pleat(h,.5,1.1,38,.016)
        b,h=cap(p,kn,an,.265,.215); b=b+pleat(h,-.1,.42,36,.015)
        l=smin(a,b,.06); suit=smin(suit,l,.08) if s<0 else np.minimum(smin(suit,a,.08),b)
        # glove: palm and fingers, cupped upward
        g=ell(p,(s*.29,-.44,.98),(.17,.12,.17))
        for i in range(4):
            x=s*(.13+.085*i); f1,_=cap(p,(x,-.43,1.10),(x*.92,-.36,1.23),.052,.048); f2,_=cap(p,(x*.92,-.36,1.23),(x*.86,-.25,1.27),.048,.04); g=smin(g,np.minimum(f1,f2),.03)
        f,_=cap(p,(s*.44,-.40,1.0),(s*.47,-.24,1.06),.055,.045); g=smin(g,f,.03)
        c,_=cap(p,(s*.52,-.455,.80),(s*.45,-.45,.86),.195,.195); hard.append(np.maximum(c,-1e3))
        # boot
        bt,_=cap(p,(s*-.10,-1.22,1.0),(s*-.42,-1.24,.92),.215,.20); hard.append(bt)
        out.append((g,3))
        k=ell(p,(s*1.22,-.93,.62),(.20,.17,.20)); hard.append(k)
        out.append((np.hypot(np.linalg.norm(p-HEAD-A([s*.60,-.02,-.02],F),axis=1),0)-.16,3))
    out.append((suit,0))
    shell=np.linalg.norm(p-HEAD,axis=1)-.63; vis=ell(p,HEAD+A([0,-.02,.17],F),(.49,.43,.50))
    cut=ell(p,HEAD+A([0,-.02,.30],F),(.545,.485,.56)); helm=np.maximum(shell,-cut); helm=smin(helm,tor(p,(0,.50,.04),.40,.085),.05)
    hard.append(helm); out.append((vis,1))
    rim=np.abs(shell+.0)-.03; rim=np.maximum(rim,np.abs(cut)-.035); out.append((rim,3))
    pack=box(p,(0,.22,-.60),(.66,.86,.27),.14); pack=np.minimum(pack,box(p,(0,1.0,-.62),(.40,.18,.18),.1)); hard.append(pack)
    chest=box(p,(0,.0,.50),(.27,.17,.10),.05,-.08); hard.append(chest)
    for x,y in ((-.14,.05),(0,.05),(.14,.05)): out.append((np.linalg.norm(p-A([x,y,.605],F),axis=1)-.042,4 if x<0 else 5 if x==0 else 6))
    out.append((box(p,(0,-.08,.60),(.18,.035,.03),.015),3))
    for s in (-1,1):
        P=[(s*.20,.12,.55),(s*.34,.30,.52),(s*.46,.25,.30),(s*.50,.10,-.30)]
        for a,b in zip(P,P[1:]): h,_=cap(p,a,b,.045,.045); out.append((h,3))
    m=hard[0]
    for h in hard[1:]: m=np.minimum(m,h)
    out.append((m,2))
    d=np.stack([o[0] for o in out]); i=d.argmin(0); return d.min(0),A([o[1] for o in out])[i]
def world(p): q=p.copy(); q[:,0]=cy*p[:,0]-sy*p[:,2]; q[:,2]=sy*p[:,0]+cy*p[:,2]; return q
def strip(y01):
    y0,y1=y01; ys=(np.arange(y0,y1)+.5)/SS; xs=(np.arange(int(W*SS))+.5)/SS
    X,Y=np.meshgrid((xs-CX)/U,-(ys-CY)/U); n=X.size; X=X.ravel().astype(F);Y=Y.ravel().astype(F)
    act=np.where((np.abs(X)<1.95)&(np.abs(Y)<1.85))[0]; z=np.full(n,2.2,F); hit=np.zeros(n,bool); mat=np.full(n,-1,np.int8)
    persp=.10
    def P(i,z): k=1+persp*(1.0-z)*.5; return np.stack([X[i]*k,Y[i]*k,z],1)
    for _ in range(70):
        if not len(act): break
        d,m=scene(world(P(act,z[act]))); z[act]-=np.maximum(d*.82,.0008); ok=d<.0025; hit[act[ok]]=True; mat[act[ok]]=m[ok]; act=act[(~ok)&(z[act]>-1.6)]
    I=np.where(hit)[0]; N=np.zeros((n,3),F); occ=np.ones(n,F); depth=np.full(n,-9,F); depth[I]=z[I]
    if len(I):
        p=P(I,z[I]); e=.004
        g=np.stack([scene(world(p+A(v,F)*e))[0]-scene(world(p-A(v,F)*e))[0] for v in ((1,0,0),(0,1,0),(0,0,1))],1); g/=np.linalg.norm(g,axis=1)[:,None]+1e-6; N[I]=g
        o=0
        for r,w in ((.08,.5),(.2,.3),(.4,.2)): o=o+w*np.clip(scene(world(p+g*r))[0]/r,0,1)
        occ[I]=o
    sh=(y1-y0,int(W*SS)); return N.reshape(*sh,3),mat.reshape(sh),depth.reshape(sh),occ.reshape(sh)
if __name__=="__main__":
    h=int(H*SS); e=np.linspace(0,h,33).astype(int)
    with Pool(8) as p: R=p.map(strip,list(zip(e,e[1:])),chunksize=1)
    np.savez(sys.argv[1],N=np.concatenate([r[0] for r in R]),m=np.concatenate([r[1] for r in R]),z=np.concatenate([r[2] for r in R]),o=np.concatenate([r[3] for r in R]))
