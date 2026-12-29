"""Alle Toene selbst erzeugt (numpy), 48 kHz, mono."""
import numpy as np,wave,os
SR=48000; A=os.path.dirname(os.path.abspath(__file__))+'/../assets/Toene'; rng=np.random.default_rng(13)
def z(d): return np.arange(int(d*SR))/SR
def band(x,a,b):
    f=np.fft.rfftfreq(len(x),1/SR); X=np.fft.rfft(x); g=1/(1+(a/np.maximum(f,1))**6)/(1+(f/b)**6); return np.fft.irfft(X*np.sqrt(g),len(x))
def rausch(d,a=20,b=20000): x=band(rng.standard_normal(int(d*SR)),a,b); return x/np.abs(x).max()
def huell(t,an,ab): return np.clip(t/an,0,1)*np.clip((t[-1]-t)/ab,0,1)
def hall(x,d=1.6,m=.35,b=5000): n=int(d*SR); h=band(rng.standard_normal(n)*np.exp(-5*np.arange(n)/n),80,b); h/=np.sqrt((h**2).sum()); L=len(x)+n; return np.concatenate([x,np.zeros(n)])*(1-m)+np.fft.irfft(np.fft.rfft(x,L)*np.fft.rfft(h,L),L)*m*1.4
def wackel(d,b,s): x=band(rng.standard_normal(int(d*SR)+SR),.3,b)[:int(d*SR)]; return 1+s*x/np.abs(x).max()
def stimme(f,rauh): p=2*np.pi*np.cumsum(f)/SR; s=sum(np.sin(p*k+k)/k**.55 for k in range(1,28)); return s/np.abs(s).max()*(1-rauh)+rauh*np.sign(np.sin(p*.5))*s/np.abs(s).max()
def formant(x,F): return sum(g*band(x,f*.86,f*1.16) for f,g in F)
def sichern(n,x,laut=.89,fade=.03):
    k=int(fade*SR); x=x-x.mean(); x[:48]*=np.linspace(0,1,48); x[-k:]*=np.linspace(1,0,k); x=x/np.abs(x).max()*laut; assert np.isfinite(x).all() and np.sqrt((x**2).mean())>.01,n
    with wave.open(f'{A}/{n}.wav','wb') as w: w.setparams((1,2,SR,0,'NONE','')); w.writeframes((x*32767).astype('<i2').tobytes())
    print(f'{n}: {len(x)/SR:.1f} s')
for i,(f0,f1,d) in enumerate(((620,1050,1.5),(340,880,1.7),(900,1400,1.2),(180,520,1.9))):
    t=z(d); f=(f0+(f1-f0)*np.minimum(1,t/.12)-220*(t/d)**2)*wackel(d,24,.11); s=sum(stimme(f*q,.45) for q in(1,1.033,1.41)); s=formant(s,((850,1),(1500,.9),(2900,1.1),(4300,.5)))+.25*rausch(d,1200,9000)*np.abs(s).max()
    s=np.tanh(3*s/np.abs(s).max())*huell(t,.012,.55); tief=np.sin(2*np.pi*(44*t+16*(1-np.exp(-9*t))))*np.exp(-3*t); sichern(f'S_Schrei_{i+1}',hall(s+1.1*tief+rausch(d,40,7000)*np.exp(-26*t)*1.3,1.3,.28))
t=z(5); x=np.zeros(len(t))
for k in range(11):                         # Silben aus Atemgeraeusch
    a=int((.25+k*.40+rng.uniform(-.06,.06))*SR); d=rng.uniform(.14,.32); u=z(d); F=[((700,1),(1300,.8),(2600,.7)),((350,.9),(2200,1),(3000,.7)),((450,1),(900,.8),(2500,.5))][k%3]; q=formant(rausch(d,300,8000),F)*np.sin(np.pi*u/d)**1.3; x[a:a+len(q)]+=q[:len(x)-a]/np.abs(q).max()*rng.uniform(.5,1)
sichern('S_Fluestern',hall(x,2.2,.5),.7)
t=z(8); x=np.zeros(len(t)); u=z(.34)
for k in range(10):
    for o,g in((0,1),(.24,.7)): a=int((.1+k*.76+o)*SR); q=np.sin(2*np.pi*(46*u+9*(1-np.exp(-26*u))))*np.exp(-13*u)*g; e=min(len(q),len(x)-a); x[a:a+e]+=q[:e]
sichern('S_Herz',x)
d=3.2; t=z(d); f=(75+45*wackel(d,3,1))*wackel(d,40,.25); p=np.cumsum(f)/SR; imp=(np.diff(np.floor(p),prepend=0)>0)*rng.uniform(.4,1,len(t)); sichern('S_Knarren',hall(formant(imp,((420,1),(980,.8),(1900,.5)))*huell(t,.4,.9),1.8,.45),.75)
d=30; t=z(d); x=band(rng.standard_normal(len(t)),40,420)+.35*band(rng.standard_normal(len(t)),400,2500)*.6; x/=np.abs(x).max(); x+=.10*np.sin(2*np.pi*88*t)+.06*np.sin(2*np.pi*133*t); sichern('S_Motor',x*wackel(d,.5,.12),.5,1.5)
d=6.5; t=z(d); fall=stimme(np.linspace(520,140,len(t))*wackel(d,9,.04),.1)*np.clip(t/3,0,1)*.45; ru=rausch(d,30,900)*np.clip(t/3.5,0,1)**2; e=3.9; k=np.maximum(0,t-e); knall=(t>e)*(rausch(d,25,5000)*np.exp(-2.2*k)*2.6+np.sin(2*np.pi*(34*k))*np.exp(-1.5*k)*1.8); ms=np.zeros(len(t))
for i in range(46): a=int((e+rng.exponential(.55))*SR); u=z(.4); q=sum(np.sin(2*np.pi*g*u) for g in rng.uniform(300,4200,4))*np.exp(-u*rng.uniform(9,26))*rng.uniform(.05,.3); n=min(len(q),len(ms)-a); ms[a:a+max(n,0)]+=q[:max(n,0)] if n>0 else 0
sichern('S_Absturz',hall(np.tanh(1.4*((fall+ru)*(t<=e)+knall+ms)),2.2,.25))
t=z(1.9); sichern('S_Gong',sum(np.where(t>o,np.sin(2*np.pi*f*(t-o))*np.exp(-3.2*np.maximum(0,t-o)),0) for o,f in((0,659),(.42,523))),.5)
t=z(1.6); sichern('S_Fund',hall(sum(np.sin(2*np.pi*f*t)*np.exp(-4*t) for f in(233,277,349,466)),1.6,.4),.6)
d=30; t=z(d); x=band(rng.standard_normal(len(t)),90,600)*wackel(d,.35,.8)+.4*band(rng.standard_normal(len(t)),500,1400)*wackel(d,.25,.9); sichern('S_Wind',x,.45,1.5)
d=30; t=z(d); x=sum(np.sin(2*np.pi*f*t+i)*wackel(d,.2,.7) for i,f in enumerate((36.7,38.9,55,58.3,73)))*.3
for i in range(13): a=int(rng.uniform(.5,28)*SR); u=z(.25); x[a:a+len(u)]+=np.sin(2*np.pi*(rng.uniform(900,1700)*u+500*u**2))*np.exp(-30*u)*.5
sichern('S_Tiefe',hall(x,2,.35)[:len(t)],.5,1.5)
d=4.5; t=z(d); x=rausch(d,400,3400)*wackel(d,6,.8)*.5+np.sin(2*np.pi*(1200+500*np.sin(2*np.pi*.9*t))*t)*.05
for k in range(9): a=int((.4+k*.38)*SR); u=z(.22); q=formant(stimme((95+rng.uniform(-12,22))*np.ones(len(u)),.35),((620,1),(1400,.8),(2500,.6)))*np.sin(np.pi*u/.22); x[a:a+len(q)]+=q/np.abs(q).max()*.55
sichern('S_Funk',band(np.tanh(2*x),350,3200),.6)
t=z(2.4); x=np.zeros(len(t))
for o in(.05,.62,1.19): u=z(.5); q=np.sin(2*np.pi*(95*u+6*(1-np.exp(-40*u))))*np.exp(-20*u)+rausch(.5,150,1800)*np.exp(-55*u)*.7; a=int(o*SR); x[a:a+len(q)]+=q
sichern('S_Klopfen',hall(x,1.1,.25))
t=z(3.4); x=sum(np.sin(2*np.pi*f*t+i)*np.exp(-(.9+.35*i)*t)/(1+.4*i) for i,f in enumerate((83,131,214,337,521,760)))+rausch(3.4,900,6000)*np.exp(-9*t)*.6+formant(rausch(3.4,200,5000),((700,1),(1500,.6)))*huell(t,.5,1.2)*wackel(3.4,18,.6)*.4; sichern('S_Metall',hall(np.tanh(1.5*x),2.2,.4),.8)
d=1.7; t=z(d); f=2350+130*np.sign(np.sin(2*np.pi*31*t)); p=2*np.pi*np.cumsum(f)/SR; x=(np.sin(p)+.3*np.sin(2*p)+.12*rausch(d,1500,6000))*huell(t,.03,.25)*(.55+.45*np.sin(2*np.pi*31*t)); sichern('S_Pfeife',hall(x,3,.55),.6)
