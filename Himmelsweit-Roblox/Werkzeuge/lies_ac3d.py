import numpy as np,shlex,re
def lade(p):
    Z=open(p,encoding='latin1').read().split('\n'); mats=[]; o=[]; i=1
    while Z[i].startswith('MATERIAL'):
        m=re.match(r'MATERIAL "(.*?)" rgb ([\d. -]+) amb.*trans ([\d.]+)',Z[i]); mats.append((m[1],[float(x) for x in m[2].split()],1-float(m[3]))); i+=1
    pos=[i]
    def objekt(off,kette):
        assert Z[pos[0]].startswith('OBJECT'),Z[pos[0]]; pos[0]+=1; name='';tex=None;loc=np.zeros(3);rot=np.eye(3);V=np.zeros((0,3));F=[];cre=45
        while True:
            z=Z[pos[0]]; pos[0]+=1; k,_,r=z.partition(' ')
            if k=='name': name=r.strip().strip('"')
            elif k=='data': pos[0]+=1
            elif k=='texture': tex=r.strip().strip('"')
            elif k=='loc': loc=np.array([float(x) for x in r.split()])
            elif k=='rot': rot=np.array([float(x) for x in r.split()]).reshape(3,3).T
            elif k=='crease': cre=float(r)
            elif k=='numvert':
                n=int(r); V=np.array([[float(x) for x in q.split()[:3]] for q in Z[pos[0]:pos[0]+n]]).reshape(-1,3); pos[0]+=n
            elif k=='SURF':
                fl=int(r,16);m=0
                while True:
                    q=Z[pos[0]].split(); pos[0]+=1
                    if q[0]=='mat': m=int(q[1])
                    if q[0]=='refs': break
                n=int(q[1]); R=[x.split() for x in Z[pos[0]:pos[0]+n]]; pos[0]+=n
                if fl&15==0 and n>=3: F.append((m,fl,[int(x[0]) for x in R],[[float(x[1]),float(x[2])] for x in R]))
            elif k=='kids':
                off2=off+loc
                if len(F): o.append(dict(name='/'.join(kette+[name]),tex=tex,V=V@rot.T+off2,F=F,crease=cre))
                for _ in range(int(r)): objekt(off2,kette+([name] if name else []))
                return
    objekt(np.zeros(3),[]); return mats,o
