"""Schneidet die Bilder aus film.py zum Video: schnitt.py <bilder> <ziel.mp4> [szene,szene]. Texte stammen aus dem Verse-Code."""
import sys,os,subprocess as sp,wave,glob,numpy as np
from PIL import Image,ImageDraw,ImageFont
BI,ZI=sys.argv[1:3]; HIER=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); B,H,F,Q,SR=1280,720,24,int(os.environ.get('FPS','12')),48000
SZ=[('titel',4.0),('flug',17.0),('schwarz',2.0),('wald',21.0),('stollen',17.5),('halle',16.5),('hoehle',16.0),('ende',4.0)]
if Q==24: SZ=[('titel',3.0),('feuer',4.0),('schwarz',.6),('schreck2',9.4),('schwarz',1.2)]      # kurzer, fluessiger Clip
elif len(sys.argv)>3: SZ=[s for s in SZ if s[0] in sys.argv[3].split(',')]
UT={'schreck2':[(.2,1.8,'Du: „Komm, wir gehen nach Hause.“'),(3.4,4.6,'Mia?'),(4.9,6.6,'Ganz nah: „Die Fahrkarten, bitte.“')],'flug':[(.4,3.3,'Nachtflug 1313. Nur noch vierzig Minuten bis nach Hause.'),(3.6,5.6,'Mia: „Bist du noch wach?“'),(5.9,9.0,'Mia: „Herr Löffel hat Angst. Er sagt, da draußen fliegt jemand mit.“'),(13.0,16.0,'Mia: „Du hast versprochen, dass du mich nicht loslässt.“')],
'wald':[(1.0,3.4,'Mein Kopf ... Mia? Mia!'),(3.8,7.0,'Ihr Platz ist leer. Der Gurt ist noch zu.'),(9.0,11.2,'Herr Löffel. Jemand hat ihm den Mund zugenäht.'),(15.0,19.0,'Mia, weit weg: „Hier unten ist es warm ...“')],
'stollen':[(.6,4.6,'Wer hat das hier gegraben? An den Balken steht überall dieselbe Zahl. 13.'),(11.5,13.8,'Es ist weg.')],
'halle':[(.5,3.8,'Koffer. Hunderte. Jeder von einem anderen Flug.'),(8.6,11.8,'Es sucht dich. Bleib von ihm weg!')],
'hoehle':[(.6,4.2,'Sitze. Von jedem Flug, der nie angekommen ist.'),(5.4,8.2,'Mia: „Du hast mich gefunden.“'),(9.0,13.2,'Mia: „Es hat meine Stimme genommen, damit du zu ihm kommst.“')]}
AU={'schreck2':[(0,6.9,'Geh zu Mia')],'wald':[(3.4,10.0,'Finde Mias Spuren: 2 / 3'),(10.0,13.6,'Finde Mias Spuren: 3 / 3'),(13.6,21,'Folge der Stimme zum Stollen')],'stollen':[(.4,14.6,'Geh tiefer in den Stollen')],'halle':[(.4,7.2,'Finde 3 Sicherungen für das Tor: 0 / 3'),(7.2,13.1,'Finde 3 Sicherungen für das Tor: 1 / 3')],'hoehle':[(.4,9,'Geh zu Mia'),(9,13.4,'Entscheide dich')]}
# Szene: (Zeit, Ton, Lautstaerke); Dauertoene haben eine Laenge
TO={'titel':[(0,'Tiefe',.5,4)],'feuer':[(0,'Wind',.6,4)],'schreck2':[(0,'Tiefe',.5,9.4),(1.4,'Knarren',.5),(3.0,'Herz',.8),(4.7,'Pfeife',.55),(6.9,'Schrei_1',1)],'flug':[(0,'Motor',.55,17),(9,'Knarren',.5),(11.0,'Gong',.5),(12.35,'Schrei_4',.55),(11.4,'Absturz',.95)],
'wald':[(0,'Wind',.6,21),(0,'Herz',.55),(10,'Fund',.5),(11.0,'Schrei_4',.35),(14.6,'Fluestern',.6)],
'stollen':[(0,'Tiefe',.6,17.5),(2,'Knarren',.4),(5.0,'Gong',.4),(6.6,'Gong',.45),(8.0,'Gong',.5),(9.2,'Gong',.6),(5.2,'Herz',.8),(11.6,'Fluestern',.4),(14.7,'Schrei_1',1)],
'halle':[(0,'Tiefe',.6,16.5),(7.1,'Fund',.5),(8.2,'Herz',.9),(10.3,'Knarren',.5),(13.2,'Schrei_2',1)],'hoehle':[(0,'Tiefe',.5,16),(3,'Fluestern',.45),(9,'Herz',.5),(13.4,'Gong',.6),(14.0,'Schrei_3',.8)],'ende':[(0,'Tiefe',.4,4)]}
P='/usr/share/fonts/opentype/inter/Inter-'; ft=lambda n,g:ImageFont.truetype(P+n+'.otf',g); K,M_,G=ft('Medium',28),ft('Bold',21),ft('Bold',92); K2=ft('Medium',19)
def text(d,x,y,t,f,c=(240,240,235),anker='mm'):
    for dx,dy in((2,2),(-1,1),(1,-1)): d.text((x+dx,y+dy),t,font=f,fill=(0,0,0),anchor=anker)
    d.text((x,y),t,font=f,fill=c,anchor=anker)
def hud(im,s,t,dauer):
    d=ImageDraw.Draw(im,'RGBA')
    if s=='titel': d.text((B/2,300),'REIHE 13',font=G,fill=(205,35,28),anchor='mm'); text(d,B/2,400,'Achtung: Horror mit lauten Schreckmomenten und flackerndem Licht.',K); text(d,B/2,446,'Vorschau aus Blender, noch nicht im Spiel aufgenommen',K2,(170,170,170))
    if s=='ende': text(d,B/2,330,'Nimmst du sie mit? Oder lässt du sie los?',ft('Bold',40)); text(d,B/2,396,'2 verschiedene Enden',K,(205,60,50))
    for a,e,x in UT.get(s,[]):
        if a<=t<e: w=d.textlength(x,font=K); d.rounded_rectangle((B/2-w/2-18,618,B/2+w/2+18,666),8,fill=(0,0,0,130)); text(d,B/2,642,x,K)
    for a,e,x in AU.get(s,[]):
        if a<=t<e: w=d.textlength(x,font=M_); d.rounded_rectangle((36,34,72+w,76),6,fill=(0,0,0,140)); d.rectangle((36,34,41,76),fill=(205,35,28)); text(d,56,55,x,M_,anker='lm')
    if s not in('titel','ende','schwarz'): d.text((B-20,H-14),'Blender-Vorschau',font=ft('Medium',15),fill=(200,200,200,120),anchor='rs')
    a=min(1,t/.35,(dauer-t)/.35) if s in('titel','ende','wald','hoehle') else min(1,t/.3)
    return im if a>=1 else Image.blend(Image.new('RGB',(B,H)),im,max(0,a))
# In diesen Zeiten keine Zwischenbilder berechnen, sonst entstehen Geisterbilder
HART={'flug':[(9,17)],'wald':[(11.2,16.6)],'stollen':[(4.9,11.5),(14.5,17.5)],'halle':[(6.9,8),(10.2,11.3),(12.9,16.5)],'hoehle':[(13.2,16)]}
def bilder(s,dauer):
    n=int(dauer*F)
    if Q==F and s not in('titel','schwarz'): yield from (Image.open(f'{BI}/{s}_{i:04}.jpg').convert('RGB').resize((B,H),Image.LANCZOS) for i in range(n)); return
    if s in('titel','ende','schwarz'): yield from (Image.new('RGB',(B,H)) for _ in range(n)); return
    p=sp.Popen(['ffmpeg','-v','error','-framerate',str(Q),'-i',f'{BI}/{s}_%04d.jpg','-vf',f'minterpolate=fps={F}:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:scd=fdiff:scd_threshold=6,scale={B}:{H}:flags=lanczos,unsharp=5:5:.5,noise=alls=5:allf=t','-f','rawvideo','-pix_fmt','rgb24','-'],stdout=sp.PIPE); im=None
    for i in range(n):
        r=p.stdout.read(B*H*3)
        if len(r)==B*H*3: im=Image.frombytes('RGB',(B,H),r)
        assert im is not None,s
        if any(a<=i/F<e for a,e in HART[s]): yield Image.open(f'{BI}/{s}_{i*Q//F:04}.jpg').convert('RGB').resize((B,H),Image.LANCZOS); continue
        yield im.copy()
    p.stdout.close(); p.wait()
ges=sum(d for _,d in SZ); ton=np.zeros(int((ges+.2)*SR)); t0=0
def lade(n): w=wave.open(f'{HIER}/assets/Toene/S_{n}.wav'); assert w.getframerate()==SR; return np.frombuffer(w.readframes(w.getnframes()),'<i2')/32768
for s,d in SZ:
    for e in TO.get(s,[]):
        x=lade(e[1])*e[2]
        if len(e)>3: n=int(e[3]*SR); x=np.resize(x,n).copy(); r=min(n//4,SR//2); x[:r]*=np.linspace(0,1,r); x[-r:]*=np.linspace(1,0,r)
        a=int((t0+e[0])*SR); x=x[:len(ton)-a]; ton[a:a+len(x)]+=x
    t0+=d
ton=np.tanh(ton*.9)*.85
w=wave.open(ZI+'.wav','wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((ton*32767).astype('<i2').tobytes()); w.close()
o=sp.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{B}x{H}','-r',str(F),'-i','-','-i',ZI+'.wav','-c:v','libx264','-crf','21','-preset','medium','-pix_fmt','yuv420p','-c:a','aac','-b:a','160k','-shortest','-movflags','+faststart',ZI],stdin=sp.PIPE)
for s,d in SZ:
    for i,im in enumerate(bilder(s,d)): o.stdin.write(hud(im,s,i/F,d).tobytes())
o.stdin.close(); assert o.wait()==0; print('Video',ges,'s',os.path.getsize(ZI)//1024,'KB')
