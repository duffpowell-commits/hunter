"""game camera, phone pixels: variants of light on one form"""
import json,sys,copy
k=sys.argv[1];c=json.load(open('/home/user/work/look/fw.json'));s0=[s for s in c['shots'] if s['name']==k][0]
V=json.loads(sys.argv[2]);base=[p for p in c['people'] if p['id']==k][0]
for i,v in enumerate(V):
    d=copy.deepcopy(c);d['name']='gv%d'%i;[p['p'].update(v) for p in d['people'] if p['id']==k];s=copy.deepcopy(s0);s['size']=[1920,1080];d['shots']=[s];json.dump(d,open(f'/home/user/work/look/gv{i}.json','w'))
