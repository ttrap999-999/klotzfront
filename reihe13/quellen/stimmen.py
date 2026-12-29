"""Englische Stimmen mit Kokoro-82M (Apache 2.0). $KOKORO = Ordner mit model.onnx und <stimme>.bin
Aufruf: stimmen.py proben <zielordner>"""
import os,sys,glob,wave,numpy as np
from scipy.signal import resample_poly,butter,sosfilt,fftconvolve
K=os.environ.get('KOKORO','/tmp/kokoro'); SR=24000; rng=np.random.default_rng(13); _k=None
def modell():
    global _k
    if _k is None:
        from kokoro_onnx import Kokoro
        z=K+'/voices.npz'; np.savez(z,**{os.path.basename(f)[:-4]:np.fromfile(f,np.float32).reshape(-1,1,256) for f in sorted(glob.glob(K+'/*.bin'))}); _k=Kokoro(K+'/model.onnx',z)
    return _k
def sag(t,v,tempo=1.,hoch=0):
    """hoch = Halbtoene. Tonhoehe durch Abspieltempo, das Sprechtempo wird vorher ausgeglichen"""
    f=2**(hoch/12); x,sr=modell().create(t,voice=v,speed=float(np.clip(tempo/f,.5,2)),lang='en-gb' if v[0]=='b' else 'en-us'); assert sr==SR
    if hoch: x=resample_poly(x,100,round(100*f))
    return x/np.abs(x).max()*.8
def filt(x,a,b): return sosfilt(butter(3,[a,b],'band',fs=SR,output='sos'),x)
def hall(x,d,m):
    n=int(d*SR); h=rng.standard_normal(n)*np.exp(-6*np.arange(n)/n); h=filt(h,150,5000); h/=np.sqrt((h**2).sum()); y=np.zeros(len(x)+n); y[:len(x)]=x; w=fftconvolve(x,h); y[:len(w)]+=m*w; return y
def norm(x,p=.85): return x/np.abs(x).max()*p
def lippen(x):
    """Fluestern: Huellkurven der Stimme auf Rauschen (Vocoder)"""
    r=rng.standard_normal(len(x)); o=np.zeros(len(x)); e=np.geomspace(150,9000,23)
    for a,b in zip(e,e[1:]): h=np.convolve(np.abs(filt(x,a,b)),np.ones(240)/240,'same'); n=filt(r,a,b); o+=n/np.sqrt((n**2).mean())*h*(b/1500)**.25
    return norm(o)
def mia(t,v='af_bella',h=3.2,w=.55): return norm(hall(sag(t,v,.92,h),.9,w*.35))
def du(t,v='am_michael'): return norm(hall(sag(t,v,.97),.35,.12))
def funk(t,v='bf_emma'): x=np.tanh(filt(sag(t,v,1.03),420,2900)*5)*.6; r=filt(rng.standard_normal(len(x)+9600),700,3500)*.035; r[4800:4800+len(x)]+=x; return norm(r)
def schaffner(t,v='bm_george',h=-5,fl=.55):
    a=sag(t,v,.72,h); b=sag(t,v,.72,h-7); n=max(len(a),len(b)); a=np.pad(a,(0,n-len(a))); b=np.pad(b,(0,n-len(b))); return norm(hall(a+.35*b+fl*lippen(a),2.0,.6))
def pause(s): return np.zeros(int(s*SR))
def sichern(p,x):
    with wave.open(p,'wb') as w: w.setparams((1,2,SR,0,'NONE','')); w.writeframes((np.clip(x,-1,1)*32767).astype('<i2').tobytes())
    print(os.path.basename(p),round(len(x)/SR,1),'s',flush=True)
if __name__=='__main__' and sys.argv[1]=='proben':
    Z=sys.argv[2]; an=lambda t:np.concatenate([sag(t,'am_michael')*.6,pause(.35)]); J=lambda *l:np.concatenate([q for x in l for q in(x,pause(.55))])
    M=('Are you still awake? You said you would fly with me.','Did you see him? He used to be a human.')
    sichern(Z+'/2_Mia_Auswahl.wav',J(*[q for n,(v,h) in zip('ABC',(('af_bella',3.2),('af_heart',4.0),('bf_isabella',3.0))) for q in(an('Mia, '+{'A':'number one','B':'number two','C':'number three'}[n]+'.'),*[mia(t,v,h) for t in M])]))
    W=('Tickets, please.','Row thirteen. Your seat is still free.')
    sichern(Z+'/3_Monster_Auswahl.wav',J(*[q for n,(v,h,f) in zip(('one','two','three'),(('bm_george',-5,.55),('am_onyx',-4,.25),('bm_lewis',-6.5,1.1))) for q in(an(f'Monster, number {n}.'),*[schaffner(t,v,h,f) for t in W])]))
    sichern(Z+'/1_Szene.wav',J(du('Hello? We crashed! Flight thirteen thirteen! My little sister is missing.'),funk('That is not funny. Flight thirteen thirteen disappeared exactly one year ago.'),du('No. I was just in there!'),funk('You were on the list. Seat thirteen B. But you never boarded.'),mia('Turn off the light. He can see the light.'),pause(.6),schaffner('Tickets, please.')))
