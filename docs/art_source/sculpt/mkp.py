"""configs for Price: pc = studio stills up close and moving; po = the stand-in office"""
import json
c=json.load(open('/home/user/work/look/cl.json'));c['name']='pc';A=c['people'][0];A.update(id='price',meshes=['price','price_head'])
c['people']=[A,dict(A,id='play',meshes=['price_play','price_case'],grip=[0,0,0]),dict(A,id='cain',meshes=['cain','cain_head'])]
def S(n,clip,t,yaw,who='price',**k):
    o=dict(name=n,size=[640,1200],fov=20,pos=[0,.95,5.6],to=[0,.93,0],pose={who:[clip,t]},move={who:[0,0,0,yaw]},hide=[x for x in('price','play','cain') if x!=who]);o.update(k);return o
c['shots']=[S('idle','Idle',.3,0),S('back','Idle',.3,150),S('walk','Walk',.25,-35),S('walk2','Walk',.75,35),S('punch','Punch_Cross',.35,-30),S('jog','Jog_Fwd',.2,-50),S('play','Idle',.3,-25,'play'),
 S('head','Idle',.3,0,size=[900,1000],fov=17,pos=[-.5,1.68,1.75],to=[-.01,1.63,0]),S('headf','Idle',.3,0,size=[900,1000],fov=17,pos=[.0,1.66,1.85],to=[0,1.63,0]),S('chead','Idle',.3,0,'cain',size=[900,1000],fov=17,pos=[-.5,1.68,1.75],to=[-.01,1.63,0]),
 S('bust','Idle',.3,0,size=[1000,1000],fov=24,pos=[.55,1.5,2.0],to=[0,1.42,0]),S('hand','Idle',.3,-20,'play',size=[900,1000],fov=22,pos=[-1.2,1.0,1.7],to=[-.27,.75,.05])]
json.dump(c,open('/home/user/work/look/pc.json','w'))
# ---- stand-in for Price & Partners: the game's own layout (desk, cabinets, runner), dressed plainly
P=dict(rim=.55,rim_c="cfd8e6",amb=.40,amb_up="c4c8cf",amb_dn="3a3230",gain=1.0)
B=[];b=lambda s,at,c,**k:B.append(dict(s=s,at=at,c=c,**k))
wl=dict(amb=.30);b([19,.1,19],[0,-.05,0],"555b63",p=dict(tile=1.5,joint="2f343a",amb=.22,vary=.10),shadow=False)
b([1.8,.02,14.6],[0,.012,.8],"4a1a1e",p=dict(amb=.20,vary=.22),shadow=False);[b([.05,.024,14.6],[s*.82,.012,.8],"8f7040",p=dict(amb=.2),shadow=False) for s in(-1,1)]
for x in(-9,9):b([.3,4.2,19],[x,2.1,0],"8e949b",p=dict(amb=.24,vary=.08),shadow=False);b([.36,1.05,19],[x,.52,0],"3f2c22",p=dict(amb=.2,grain=.35),shadow=False);b([.42,.10,19],[x,1.08,0],"5a4030",p=dict(amb=.2,grain=.3),shadow=False)
b([18,4.2,.3],[0,2.1,-9.2],"8e949b",p=dict(amb=.24,vary=.08),shadow=False);b([18,1.05,.36],[0,.52,-9.2],"3f2c22",p=dict(amb=.2,grain=.35),shadow=False)
for x in(-7.2,-5.2,5.2,7.2):b([1.5,2.6,.1],[x,2.45,-9.05],"cfdcea",p=dict(glow=.55,vary=.05),shadow=False);b([.07,2.6,.14],[x,2.45,-9.02],"4a4f55",shadow=False);b([1.5,.07,.14],[x,2.6,-9.02],"4a4f55",shadow=False)
wd=dict(amb=.24,grain=.40,vary=.2)
b([3.6,.09,1.15],[0,.92,-7.7],"5c3b27",p=wd);b([3.4,.82,.95],[0,.46,-7.7],"43291b",p=wd);[b([.95,.6,.03],[x,.48,-7.21],"553522",p=wd) for x in(-1.1,0,1.1)]
b([.5,.03,.36],[-.5,.98,-7.6],"d9d4c6",yaw=8);b([.5,.05,.36],[.55,.99,-7.75],"d9d4c6",yaw=-6);b([.10,.34,.10],[1.35,1.13,-7.8],"9a7a42");b([.44,.12,.20],[1.35,1.34,-7.75],"2f5a45",p=dict(glow=.25))
b([.86,1.45,.16],[0,1.0,-8.55],"3a1c17",p=wd)
for x,z0,z1 in((-7.9,-3,0),(7.9,1,4)):
    b([1.0,1.8,3.0],[x,.9,(z0+z1)/2],"4c5259",p=dict(amb=.24,vary=.1));f=.51 if x<0 else -.51
    for k in range(3):
        for h in range(4):b([.03,.38,.9],[x+f,.26+h*.43,z0+.5+k],"646b73",p=dict(amb=.24,vary=.1));b([.05,.04,.22],[x+f*1.05,.33+h*.43,z0+.5+k],"b9a070")
for x,z,y in((-1.35,-5.4,14),(1.45,-5.5,-12)):b([.62,.12,.6],[x,.46,z],"5a2222",yaw=y,p=dict(amb=.24,vary=.2));b([.62,.6,.10],[x,.80,z+.27],"5a2222",yaw=y,p=dict(amb=.24,vary=.2));b([.54,.40,.50],[x,.2,z],"33211a",yaw=y)
G=dict(size=[1920,1080],fov=45,dist=7.5)
o=dict(name='po',env=dict(bg="0f1216",glow=.35,thr=.95),boxes=B,people=[dict(id='price',meshes=['price_play','price_case','price_horns'],shadow_only=['price_horns'],grip=[1,0,0],pos=[0,0,0],yaw=0,p=P),dict(id='hero',meshes=['price','price_head','price_case','price_horns'],shadow_only=['price_horns'],grip=[1,0,0],pos=[0,0,0],yaw=0,p=P),dict(id='cain',meshes=['cain_play'],pos=[0,0,0],yaw=0,p=P)],
 lights=[dict(t='dir',pos=[4.4,3.9,5.2],to=[0,0,0],c="fff0dc",e=.95,s=True,far=22.,blur=.35,bias=.05,nb=1.6,id='key'),dict(t='spot',pos=[.35,1.66,-5.1],to=[2.7,1.6,-8.2],c='ffe6c4',e=2.9,r=9.,ang=36,a=.5,aa=.6,s=True,blur=.5,bias=.03,nb=1.2,id='lamp'),dict(t='dir',pos=[-4,6,-6],to=[0,0,0],c="b8cbe6",e=.32,id='win'),dict(t='omni',pos=[-1.4,2.6,2.0],c="dfe6f0",e=.55,r=5.,a=.8,id='heros',hero='price')],
 shots=[dict(G,name='g_meet',game=[-.4,0,-1.2],move=dict(price=[-1.9,0,-2.6,35],cain=[.9,0,.6,200]),pose=dict(price=['Idle',.6],cain=['Idle',.3]),hide=['hero','lamp']),
  dict(G,name='g_walk',game=[-1.2,0,-.6],move=dict(price=[-1.4,0,-.4,40]),pose=dict(price=['Walk',.25]),hide=['hero','cain','lamp']),
  dict(name='tell',size=[1600,1000],fov=23,pos=[1.95,1.60,-4.35],to=[2.93,1.60,-8.6],move=dict(hero=[2.45,0,-7.85,-14]),pose=dict(hero=['STAND',0.]),hide=['price','cain','key'])]) 
o['clip']=dict(size=[1280,720],fps=24,dist=7.5,hide=['hero','cain','lamp'],segs=[dict(clip='Idle',a=[-2.6,0,-4.6],b=[-2.6,0,-4.6],y=[30,30],d=1.2),dict(clip='Walk',a=[-2.6,0,-4.6],b=[-1.3,0,-1.4],y=[22,22],d=2.6),dict(clip='Walk',a=[-1.3,0,-1.4],b=[-3.6,0,.2],y=[22,-55],d=2.1),dict(clip='Idle',a=[-3.6,0,.2],b=[-3.6,0,.2],y=[-55,40],d=1.6),dict(clip='Punch_Cross',a=[-3.6,0,.2],b=[-3.6,0,.2],y=[40,40],d=.9,loop=False),dict(clip='Idle',a=[-3.6,0,.2],b=[-3.6,0,.2],y=[40,40],d=1.0)])
json.dump(o,open('/home/user/work/look/po.json','w'))
