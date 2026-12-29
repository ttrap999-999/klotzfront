"""Simuliert ein echtes Feuer (2D-Stroemung mit Auftrieb) und schreibt T_Flamme.png: 64 Bilder als 8x8-Tafel, laeuft endlos."""
import numpy as np,os
from PIL import Image
H=os.path.dirname(os.path.abspath(__file__)); W,HO,N=160,160,64; rng=np.random.default_rng(13)
Y,X=np.mgrid[0:HO,0:W].astype(float); kx=np.fft.fftfreq(W)*2*np.pi; ky=np.fft.fftfreq(HO)*2*np.pi; KX,KY=np.meshgrid(kx,ky); K2=KX**2+KY**2; K2[0,0]=1
def hol(f,y,x):
    x=np.clip(x,0,W-1.001); y=np.clip(y,0,HO-1.001); i=x.astype(int); j=y.astype(int); a=x-i; b=y-j
    return (f[j,i]*(1-a)+f[j,i+1]*a)*(1-b)+(f[j+1,i]*(1-a)+f[j+1,i+1]*a)*b
u=np.zeros((HO,W)); v=np.zeros((HO,W)); T=np.zeros((HO,W)); bilder=[]; q=rng.uniform(0,6.28,(7,)); mitte=W/2
rand=np.clip(np.minimum(X,W-1-X)/22,0,1)*np.clip((HO-1-Y)/30,0,1)      # y=0 ist der Boden
START,BLEND=170,24
for s in range((START+N+BLEND)*2):
    t=s*.5; br=30+3*np.sin(t*.31); qu=np.zeros((HO,W))
    for k in range(7): x0=mitte+(k-3)*8+3*np.sin(t*(.23+.05*k)+q[k]); qu+=(.62+.38*np.sin(t*(.42+.07*k)+q[k]*2))*np.exp(-((X-x0)/6)**2-((Y-7)/5)**2)
    T=np.maximum(T,np.clip(qu,0,1)); v+=T*.30; rr=rng.standard_normal((HO,W)); rr=np.fft.ifft2(np.fft.fft2(rr)*np.exp(-K2*18)).real; u+=rr/rr.std()*.13*(T>.06)
    # Wirbel verstaerken
    w=np.gradient(v,axis=1)-np.gradient(u,axis=0); gy,gx=np.gradient(np.abs(w)); l=np.hypot(gx,gy)+1e-5; u+=.16*gy/l*w; v-=.16*gx/l*w
    a,b=np.fft.fft2(u),np.fft.fft2(v); a[0,0]=b[0,0]=0; d=(KX*a+KY*b)/K2; u=np.fft.ifft2(a-KX*d).real*.955; v=np.fft.ifft2(b-KY*d).real*.955
    u-=(u*rand).sum()/rand.sum()*.9; u*=np.where(T<.02,.90,1); v*=np.where(T<.02,.90,1); sp=np.maximum(np.hypot(u,v)/4.2,1); u/=sp; v/=sp
    u-=(X-mitte)*.0035*np.clip(Y/60,0,1); zug=2.7*np.exp(-((X-mitte)/34)**2)*np.clip(Y/14,.25,1)*(1+.18*np.sin(t*.37)); sog=-(X-mitte)*.020*np.clip(Y/50,0,1.3)+.9*np.sin(Y*.055-t*.21)*np.clip(Y/70,0,1); yy,xx=Y-v*.8-zug,X-u*.8-sog; u,v,T=hol(u,yy,xx),hol(v,yy,xx),hol(T,yy,xx); T=np.clip(T*.988-.0085,0,1.2)*np.where(rand<1,.85+.15*rand,1); v*=np.where(Y<2,.3,1)
    if s%2==0 and s//2>=START: bilder.append((T*rand)[::-1].copy())
A=np.array(bilder); f=np.linspace(0,1,BLEND)[:,None,None]; B=A[:N].copy(); B[:BLEND]=A[N:N+BLEND]*(1-f)+A[:BLEND]*f     # Ende laeuft weich in den Anfang
h=np.clip(B/np.percentile(B,99.7),0,1); st=[0,.10,.28,.50,.75,1]; F=[[0,0,0],[.20,.012,0],[.78,.09,.004],[1,.26,.015],[1,.50,.06],[1,.74,.24]]
farbe=np.stack([np.interp(h,st,[c[i] for c in F]) for i in range(3)]+[np.clip(h*2.6-.06,0,1)],-1); farbe[...,:3]=farbe[...,:3]**(1/2.2)
tafel=np.zeros((2048,2048,4),'uint8')
for i in range(N): tafel[i//8*256:i//8*256+256,i%8*256:i%8*256+256]=np.array(Image.fromarray((farbe[i]*255).astype('uint8'),'RGBA').resize((256,256),Image.BICUBIC))
Image.fromarray(tafel,'RGBA').save(H+'/../assets/Texturen/T_Flamme.png'); d=[float(np.abs(B[i]-B[(i+1)%N]).mean()) for i in range(N)]; print('Sprung am Ende',round(d[-1],4),'Mittel',round(float(np.mean(d)),4)); assert d[-1]<2*np.mean(d)
