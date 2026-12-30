import numpy as np, cairo, math, random, sys
from PIL import Image, ImageFilter
import json
C=json.load(open(sys.argv[3])); D_,M_,L_,A_=[np.array(C[k]) for k in ("deep","mid","pale","accent")]; T_=np.array(C["tint"]); mx=lambda a,b,f:tuple(a*(1-f)+b*f)
W,H=1920,1080; CX,CY,U=980,560,232
g=np.load(sys.argv[1]); N,m,z,o=g["N"],g["m"],g["z"],g["o"]; h,w=m.shape; ss=w/W; on=m>=0
Y,X=np.mgrid[0:h,0:w]; X=((X+.5)/ss-CX)/U; Y=-((Y+.5)/ss-CY)/U; P=np.stack([X,Y,np.where(on,z,0)],-1)
nrm=lambda v:np.array(v)/np.linalg.norm(v)
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
# --- cool key light in soft steps, like flat ink washes
key=np.clip(N@nrm([.55,.75,.35]),0,1)*(.35+.65*o); fill=np.clip(N@nrm([-.3,.2,.9]),0,1)*o
t=.62*key+.30*fill; q=5; st=(np.floor(t*q)+smooth(.35,.65,t*q%1))/q; t=.55*st+.45*t
base={0:(.150,.182,.208),1:(.018,.028,.036),2:(.225,.262,.290),3:(.070,.086,.100),4:tuple(M_),5:tuple(A_),6:tuple(M_)}
alb=np.zeros((h,w,3)); 
for k,c in base.items(): alb[m==k]=c if k>3 else np.dot(c,[.3,.5,.2])*T_
col=alb*(.12+1.02*t[...,None])
# --- light thrown by the aurora
for pos,c,s,k in [((-.42,.10,1.35),mx(M_,L_,.2),1.15,3.2),((-.95,.75,.9),mx(D_,M_,.75),.95,3.0),((-.20,-.15,1.55),tuple(L_),.45,5.0),((-.62,-.35,1.5),tuple(A_),.50,6.0)]:
    v=np.array(pos)-P; d2=(v**2).sum(-1); l=np.clip((N*v).sum(-1)/np.sqrt(d2),0,1)*o/(1+k*d2)*s; l=np.where(m==1,0,l); l=.6*l+.4*np.floor(l*7)/7
    col+=l[...,None]*np.array(c)*(.34+1.3*alb)*1.45
# --- cross-contour hatching, light in lit areas, dark in shade
c1=(P@nrm([.25,1,.55]))*46; c2=(P@nrm([1,-.35,.6]))*46
tri=lambda x:np.abs((x%1)-.5)*2
hat=smooth(.0,.22,tri(c1)-(1-np.clip(.62-t*1.3,0,.62))+.0); hat2=smooth(0,.22,tri(c2)-(1-np.clip(.34-t*1.3,0,.34)))
suit=np.isin(m,(0,2)); col*=np.where(suit,1-.62*hat,1)[...,None]; col*=np.where(suit,1-.5*hat2,1)[...,None]
hl=smooth(0,.2,tri(c1+.5)-(1-np.clip((t-.42)*.5,0,.25)))*suit; col+=hl[...,None]*T_*.24
# --- visor reflects the aurora
R=2*N[...,2:3]*N-np.array([0,0,1.]); vis=m==1; u,vv=R[...,0],R[...,1]
wave=.10*np.sin(u*5+1)+.05*np.sin(u*13); refl=np.zeros((h,w,3))
for off,c,wd in [(-.30,A_,.04),(-.17,L_,.07),(.0,M_,.10),(.17,mx(D_,M_,.4),.11),(.34,D_,.09)]:
    refl+=np.exp(-((vv-u*.75-off-wave-.05)/wd)**2)[...,None]*np.array(c)*(.35+.65*tri(vv*34+u*8))[...,None]
fade=smooth(.55,-.55,u)*smooth(-.98,-.4,vv)*smooth(.95,.5,vv); col+=np.where(vis[...,None],refl*fade[...,None]*.62,0)
glint=np.exp(-(((u-.42)/.13)**2+((vv-.62)/.05)**2)); col+=np.where(vis[...,None],glint[...,None]*np.array([.75,.9,.95]),0)
# --- ink outlines, and an icy rim on the edge facing the light
zz=np.where(on,z,-4.); r=max(1,round(ss*.8)); sh=lambda a,dx,dy:np.roll(np.roll(a,dx,1),dy,0)
e=np.zeros((h,w))
for dx,dy in ((r,0),(-r,0),(0,r),(0,-r)): e=np.maximum(e,smooth(.05,.12,sh(zz,dx,dy)-zz)*on); e=np.maximum(e,smooth(.35,.7,1-(sh(N,dx,dy)*N).sum(-1))*on*(sh(m,dx,dy)>=0)*.85)
col*=(1-.92*e)[...,None]
R2=round(ss*2.0); out=np.zeros((h,w))
for a in np.linspace(0,2*math.pi,12,endpoint=False): out=np.maximum(out,(~(sh(on,round(R2*math.cos(a)),round(R2*math.sin(a)))))*on)
face=np.clip(N[...,:2]@nrm([.62,.78]),0,1); rim=out*smooth(.25,.75,face); face2=np.clip(N[...,:2]@nrm([-.9,.3]),0,1)*out
col=col*(1-rim[...,None])+rim[...,None]*T_*.68; col+=face2[...,None]*M_*.55
inner=smooth(.80,.97,1-N[...,2])*face*on*(~vis)*.35; col+=inner[...,None]*T_*.58
fig=np.dstack([np.clip(col,0,1),on.astype(float)]); fig[...,:3]*=fig[...,3:]
fig=Image.fromarray((fig*255+.5).astype("uint8"),"RGBA").resize((W,H),Image.BOX)
# ---------- aurora
random.seed(11); rnd=random.random
def ctx(): s=cairo.ImageSurface(cairo.FORMAT_ARGB32,W,H); c=cairo.Context(s); c.set_operator(cairo.OPERATOR_ADD); c.set_line_cap(cairo.LINE_CAP_ROUND); return s,c
K=[(872,628),(846,566),(768,490),(690,408),(668,306),(726,226),(850,186),(985,178),(1120,152),(1235,176),(1330,240),(1430,232)]
def cr(s):
    s=min(max(s,0),.9999)*(len(K)-1); i=int(s); f=s-i; p=[K[min(max(i+j,0),len(K)-1)] for j in (-1,0,1,2)]
    return [ .5*(2*p[1][a]+(p[2][a]-p[0][a])*f+(2*p[0][a]-5*p[1][a]+4*p[2][a]-p[3][a])*f*f+(3*p[1][a]-p[0][a]-3*p[2][a]+p[3][a])*f**3) for a in (0,1)]
PAL=[mx(D_*.6,M_,0),mx(D_,M_,.10),mx(D_,M_,.45),mx(D_,M_,.95),mx(M_,L_,.5),tuple(L_),tuple(A_)]
def pal(x): x=min(max(x,0),.9999)*(len(PAL)-1); i=int(x); f=x-i; return [PAL[i][k]*(1-f)+PAL[i+1][k]*f for k in range(3)]
wid=lambda s:(50-26*math.exp(-((s-.10)/.06)**2)*0+42*min(1,s*2.2))*(1-.45*max(0,s-.6)/.4)
Bs,B=ctx(); Fs,FC=ctx(); n=130
for j in range(230):
    u=rnd()*2-1; ph=rnd()*6.28; a=.6+rnd()*1.1; s1=.42+.58*rnd()**.9; pts=[]
    for i in range(n):
        s=i/(n-1)*s1; x,y=cr(s); x2,y2=cr(s+.004); tx,ty=x2-x,y2-y; L=math.hypot(tx,ty)+1e-6; nx,ny=-ty/L,tx/L
        tw=math.cos(s*7.5+.6); k=wid(s)*(u*(.35+.65*abs(tw))+.16*math.sin(s*22*a+ph)+.10*math.sin(s*51*a+ph*2)); pts.append((x+nx*k,y+ny*k,s))
    lw=.7+1.1*rnd()**2
    for (x0,y0,s),(x1_,y1_,_) in zip(pts,pts[1:]):
        c=pal(.5+u*.42+.16*math.sin(s*6+ph*.15)); al=(.62*(1-(s/s1)**3))*(.5+.5*rnd())*(.10+.90*min(1,max(0,(s-.012-.05*abs(math.sin(ph*3)))/.20))); T=B if s>.30 else FC
        T.set_source_rgba(*c,al); T.set_line_width(lw); T.move_to(x0,y0); T.line_to(x1_,y1_); T.stroke()
# curtain rays rising off the ribbon
for j in range(520):
    s=.34+.62*rnd(); x,y=cr(s); u=rnd()*2-1; y+=u*wid(s)*.6; L=(30+95*rnd())*(1-.4*s); c=pal(.42+u*.3+.2*math.sin(s*9))
    gr=cairo.LinearGradient(x,y,x+5,y-L); gr.add_color_stop_rgba(0,*c,.20); gr.add_color_stop_rgba(1,*c,0); B.set_source(gr); B.set_line_width(1+1.6*rnd()); B.move_to(x,y); B.line_to(x+5,y-L); B.stroke()
# drops spilling between the fingers
for j in range(26):
    x=872+random.gauss(0,46); y=655+abs(random.gauss(0,70)); L=6+30*rnd(); c=pal(rnd()); FC.set_source_rgba(*c,.55); FC.set_line_width(1.3); FC.move_to(x,y-L); FC.line_to(x,y); FC.stroke(); FC.arc(x,y,1.3+1.6*rnd(),0,7); FC.set_source_rgba(*c,.9); FC.fill()
# loose sparks
for j in range(210):
    s=rnd()**1.3*.95; x,y=cr(s); d=random.gauss(0,1)*wid(s)*1.15; x+=d; y+=random.gauss(0,1)*wid(s)*.9; T=FC if s<.3 else B
    T.set_source_rgba(*pal(rnd()),.35+.6*rnd()); T.arc(x,y,.7+1.7*rnd()**3,0,7); T.fill()
def pil(s): s.flush(); a=np.frombuffer(s.get_data(),np.uint8).reshape(H,W,4)[...,[2,1,0]].astype(float); return a/255
B_,F_=pil(Bs),pil(Fs); blur=lambda a,r:np.asarray(Image.fromarray((np.clip(a,0,1)*255).astype("uint8")).filter(ImageFilter.GaussianBlur(r))).astype(float)/255
bg=np.zeros((H,W,3))+np.array(C['bg'])/255; sc,c=ctx(); random.seed(4)
for j in range(300): v=rnd(); c.set_source_rgba(*(T_*.88),.10+.5*v**3); c.arc(rnd()*W,rnd()*H,.5+.8*v**4,0,7); c.fill()
bg+=pil(sc); bg+=B_*.80+blur(B_,14)*.22+blur(B_,46)*.12
f=np.asarray(fig).astype(float)/255; a=f[...,3:]; im=bg*(1-a)+f[...,:3]; im+=F_*.80+blur(F_,10)*.26+blur(F_,34)*.10
rng=np.random.default_rng(1); im+=rng.normal(0,.0035,(H,W,1)); Image.fromarray((np.clip(im,0,1)*255+.5).astype("uint8")).save(sys.argv[2],optimize=False)
