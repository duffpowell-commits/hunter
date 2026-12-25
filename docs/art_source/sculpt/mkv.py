"""configs for Vesper: vc = studio stills, vp = the Pews"""
import json,random
W='/home/user/work/look/';c=json.load(open(W+'cl.json'));c['name']='vc';A=c['people'][0]
c['people']=[dict(A,id='v',meshes=['vesper','vesper_head']),dict(A,id='t',meshes=['vesper','vesper_head','vesper_halo'],pm=dict(vesper_halo=dict(emit=.35))),dict(A,id='play',meshes=['vesper_play']),dict(A,id='price',meshes=['price','price_head']),dict(A,id='cain',meshes=['cain','cain_head'])]
ids=[p['id'] for p in c['people']]
def S(n,clip,t,yaw,who='v',**k):
    o=dict(name=n,size=[700,1200],fov=20,pos=[0,.97,5.8],to=[0,.95,0],pose={who:[clip,t]},move={who:[0,0,0,yaw]},hide=[x for x in ids if x!=who]);o.update(k);return o
H=dict(size=[900,1000],fov=17,pos=[-.5,1.68,1.75],to=[-.01,1.63,0])
c['shots']=[S('idle','Idle_Talking',.6,0),S('back','Idle_Talking',.6,150),S('walk','Walk_Formal',.25,-35),S('walk2','Walk',.7,40),S('spell','Spell_Simple_Idle',.4,-15),S('punch','Punch_Cross',.35,-30),S('play','Idle_Talking',.6,-25,'play'),
 S('head','Idle_Talking',.6,0,**H),S('headf','Idle_Talking',.6,0,**dict(H,pos=[0,1.66,1.85],to=[0,1.63,0])),S('turned','Spell_Simple_Idle',.4,0,'t',size=[1000,1000],fov=26,pos=[.45,1.6,2.3],to=[0,1.55,0]),S('phead','Idle',.3,0,'price',**H),S('chead','Idle',.3,0,'cain',**H)]
json.dump(c,open(W+'vc.json','w'))
o=json.load(open(W+'pwb.json'));o['name']='vp';random.seed(6);K=o['people'][0];P=K['p']
wax=[]
z=-6.6;x=0.
while z<-1.2:
    z+=random.uniform(.10,.34);x=.16*random.choice([-1,1])*random.uniform(.5,1.3);r=random.choice([.012,.018,.026,.036]);wax.append(dict(cyl=1,s=[r,.008],at=[x,.028,z],c='e8d8b0',p=dict(amb=.45,vary=.05),shadow=False,id='wax'))
o['boxes']=wax;hl=dict(o['lights'][-1]);o['lights']=o['lights'][:-1]+[dict(hl,id='h1',hero='v'),dict(hl,id='h2',hero='cain'),dict(t='omni',pos=[0,1.9,.75],c='ffb45a',e=.75,r=3.6,a=.8,id='fire',hero='t'),dict(t='omni',pos=[0,2.05,-4.9],c='ffa040',e=2.6,r=4.6,a=1.1,id='fire2'),dict(hl,id='h3',hero='t',e=.9),dict(t='omni',pos=[-.9,1.85,-3.2],c='ffd9a8',e=.9,r=3.2,a=.7,id='face')]
V=dict(P,gain=.94);o['people']=[dict(K,id='w',meshes=['vesper_play','vesper_halo'],p=V,pm=dict(vesper_halo=dict(emit=.9,amb=.6))),dict(K,id='v',meshes=['vesper_play'],p=V),dict(K,id='t',meshes=['vesper_play','vesper_halo'],p=V,pm=dict(vesper_halo=dict(emit=.9,amb=.6))),K,dict(K,id='big',meshes=['vesper','vesper_head'],p=dict(P,rim=.4))]
G=dict(size=[1920,1080],fov=45,dist=7.5)
o['shots']=[dict(G,name='g_meet',game=[0,0,-3.7],move=dict(v=[0,0,-5.3,0],cain=[.45,0,-1.9,185]),pose=dict(v=['Idle_Talking',.6],cain=['Idle',.3]),hide=['w','t','fire','fire2','h3','big','face']),
 dict(G,name='g_turn',game=[0,0,-3.7],move=dict(t=[0,0,-5.3,0],cain=[.45,0,-1.9,185]),pose=dict(t=['Spell_Simple_Idle',.4],cain=['Idle',.3]),hide=['w','v','h1','big','face']),
 dict(name='tell',size=[1600,1000],fov=15,pos=[-.55,1.66,-2.45],to=[.10,1.60,-4.75],move=dict(big=[.0,0,-4.75,-12],v=[0,0,-4.75,0]),pose=dict(big=['Idle_Talking',.6]),hide=['w','v','t','fire','fire2','h3','cain'])]
o['clip']=dict(size=[1280,720],fps=24,dist=7.5,turn=['fire','fire2'],hide=['v','cain','h2','t','fire','fire2','h3','big','face'],segs=[dict(clip='Idle_Talking',a=[0,0,-5.8],b=[0,0,-5.8],y=[0,0],d=1.6),dict(clip='Walk_Formal',a=[0,0,-5.8],b=[0,0,-2.6],y=[0,0],d=3.0),dict(clip='Idle_Talking',a=[0,0,-2.6],b=[0,0,-2.6],y=[0,25],d=1.5),dict(clip='Spell_Simple_Idle',a=[0,0,-2.6],b=[0,0,-2.6],y=[25,0],d=2.6,turn=1)])
json.dump(o,open(W+'vp.json','w'))
