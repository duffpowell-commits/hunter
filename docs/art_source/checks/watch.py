import os,time,json,sys
b=sys.argv[1]; out=sys.argv[2]
last=None;n=0
while not os.path.exists(out+'/STOP'):
    d=None
    for r,_,f in os.walk(b):
        if 'run.json' in f: d=r
    if not d: time.sleep(.2); continue
    while not os.path.exists(out+'/STOP'):
        try:
            s=os.stat(d+'/run.json'); k=(s.st_mtime_ns,s.st_ino)
            if k!=last:
                p=open(d+'/profile.json','rb').read(); t=open(d+'/run.json','rb').read(); p2=open(d+'/profile.json','rb').read()
                if p==p2:
                    last=k; j=json.loads(t); m=j.get('realm',{})
                    if j.get('where')=='quarry':
                        n+=1
                        open(f'{out}/{n:04d}.run.json','wb').write(t); open(f'{out}/{n:04d}.profile.json','wb').write(p)
        except FileNotFoundError: pass
        time.sleep(.002)
