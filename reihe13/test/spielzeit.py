#!/usr/bin/env python3
"""Schaetzt die Spielzeit. Texte und Pausen kommen exakt aus dem Verse-Code, Laufwege aus geraete.csv.
ANNAHMEN: Kenner laeuft 4,5 m/s direkt. Erstes Mal: 2,2 m/s im Dunkeln, dreifacher Weg durch Suchen,
12 s je Fundstelle zum Umschauen, 60 s je Escape-Raetsel (Kenner 12 s), 8 s je Zettel (Kenner liest keinen), und das Wesen erwischt einen 1x im Forsthaus-, Hallen-, Schacht- und Fluchtteil."""
import re,os,csv,math
H=os.path.dirname(os.path.abspath(__file__))+'/..'; c=open(H+'/verse/reihe13_spiel_device.verse',encoding='utf-8').read()
F={m[1]:m[2] for m in re.finditer(r'^    (\w+)(?:<\w+>)?\([^\n]*\)(?:<\w+>)*:[^\n]* =\n((?:        .*\n|\n)+)',c,re.M)}
text=lambda z:sum(max(2.6,len(t.encode())*.068)+.5 for t in re.findall(r'"((?:[^"])*)"',z))
def fest(n):
    s=F[n]; r=sum(text(m[1]) for m in re.finditer(r'(?<!Fund\()Rede\(array\{(.*)\}\)',s)); return r+sum(float(x) for x in re.findall(r'Sleep\((\d+\.\d+)\)',s) if float(x)>=.7)+sum(float(x) for x in re.findall(r'Blende\([\d.]+, ([\d.]+)\)',s))
fund={int(m[1]):text(m[2]) for m in re.finditer(r'Fund\((\d+), array\{(.*)\}\)',c)}; fund[10]=fund[11]=text('"Ein Kanister. Halb voll."')
P={int(re.match(r'Knopf_(\d+)',g['Name'])[1]):(int(g['X'])/100,-int(g['Y'])/100) for g in csv.DictReader(open(H+'/geraete.csv',encoding='utf-8')) if g['Typ']=='Button'}
K=[('1 Flugzeug',['KapitelFlugzeug'],[],[],0),('2 Wald',['KapitelWald'],[(-5,97.5),1,0,31,32,2,(21,100.4),(-8,100.4)],[0,1,2,31,32],0),
('3 Forsthaus',['KapitelHuette','Belagerung'],[(-14,500),14,10,15,11,12,13,16,17,(-13,500)],[10,11,14,15,16,17],25),('  Zurück am Gitter',['KapitelGitter'],[(-7,100),34],[],0),('4 Stollen',['KapitelStollen'],[(1,200),(21,200)],[],0),
('5 Schlafkammern',['KapitelKammern'],[(1,600),18,20,19,25,21,(25,600),(28,600)],[18,19,20,21,25],0),('6 Kofferhalle',['KapitelHalle'],[(1,300),6,3,5,4,30,7,(25.4,300)],[6,30],35),('7 Schacht 13',['KapitelSchacht'],[(1.5,698.5),26,27,28,29],[],40),('8 Höhle',['KapitelHoehle','HoehlenSchreck'],[(-8.4,400),(-3,400)],[],0),('9 Flucht und Ende 1',['EndeLoslassen'],[(22,600),(1,600)],[],25)]
g1=g2=0; print(f'{"Kapitel":22}{"Kenner":>8}{"Erstes Mal":>12}   (Minuten)')
for n,fn,w,fu,ex in K:
    f=sum(map(fest,fn)); q=[P[p] if isinstance(p,int) else p for p in w]; d=sum(math.dist(a,b) for a,b in zip(q,q[1:])); d+=30 if '7' in n else 45 if '9' in n else 0; tx=sum(fund[i] for i in fu); halt=sum(isinstance(p,int) for p in w)
    ra,ze={'3 F':(1,2),'4 S':(0,1),'5 S':(4,5),'6 K':(0,1),'7 S':(0,1)}.get(n[:3],(0,0)); raeder=((6 if '5' in n else 0)+ra*12,(45 if '5' in n else 0)+ra*60+ze*8); a=f+d/4.5+halt*1.5+tx*.4+raeder[0]; b=f+3*d/2.2*(1 if '9' not in n else .35)+halt*12+tx*.8+ex+raeder[1]; g1+=a; g2+=b; print(f'{n:22}{a/60:8.1f}{b/60:12.1f}')
print(f'{"Gesamt":22}{g1/60:8.1f}{g2/60:12.1f}')
