"""the Pews scene: game space, Y up, altar at -Z, door at +Z"""
import json,sys,random
random.seed(4)
R=[]
def add(mesh,at,**k): R.append(dict(mesh='pw_'+mesh,at=at,**k))
P=dict(amb=.13,amb_up="8fa0c4",amb_dn="08080a")
fl,fb=[],[]
for i in range(-2,3):
    for k in range(-4,4):
        z=k*3.0+1.5; x=i*3.0; bad=z<-3.2 or (z<0 and random.random()<.35); (fb if bad else fl).append([x,0,z,random.choice([0,180])])
add('flag',fl,p=P,shadow=False); add('flagb',fb,p=P,shadow=False)
add('runner',[[0,0,z] for z in(6,3,0)],p=P,shadow=False); add('runnerb',[[0,0,-3,0],[0,0,-6,180]],p=P,shadow=False)
# rows match the game's three pews a side (z -1, -3.1, -5.2); the two by the door are added so the church reads as a church
add('pew',[[s*2.5,0,z] for s in(-1,1) for z in(3.3,1.15)]+[[-2.5,0,-.95]],p=P); add('pewb',[[2.5,0,-.95,3],[-2.55,0,-3.0,-6],[2.62,0,-3.05,11,1,-1],[-2.7,0,-5.2,14,1,-1],[2.45,0,-5.15,-4]],p=P)
wz=-10.0; add('wall',[[-7,0,z,90] for z in(1.75,5.25)]+[[7,0,z,-90] for z in(1.75,5.25)],p=P,shadow=False); add('wallb',[[-3.5,0,wz],[3.5,0,wz],[-7,0,-1.75,90],[7,0,-1.75,-90],[-7,0,-5.25,90],[7,0,-5.25,-90],[-7,0,-8.75,90],[7,0,-8.75,-90],[-7,0,wz],[7,0,wz]],p=P,shadow=False); add('wallc',[[0,0,wz]],p=P,shadow=False)
add('altar',[[0,0,-8.5]],p=P)
C=dict(P,emit=1.6,amb=.8,amb_up='c9a26a',amb_dn='6b4a28'); add('candles',[[-1.62,0,-8.1,20],[1.66,0,-8.15,190,1.1],[-1.25,0,-5.9,70,.8],[1.02,0,-4.1,140,.62]],p=C,shadow=False); add('candles2',[[-.55,.94,-8.5,0,.75],[.6,.94,-8.45,120,.75],[-1.05,0,-2.2,10,.8],[1.3,0,-6.6,200],[.95,0,-1.75,250,.7],[-3.2,.44,-5.25,30,.7],[2.9,0,-7.2,80,1.1],[-2.6,0,-7.4,300,1.2]],p=C,shadow=False)
add('door',[[4.6,0,5.4,-90]],p=P)
gold="ffb45a"; moon="8ea6d8"
L=[dict(t='dir',pos=[-3.4,7,3.4],to=[0,0,0],c=moon,e=.50,s=True,blur=.4,bias=.06,nb=2.2,id='moon'),
   dict(t='spot',pos=[1.5,6.4,5.4],to=[0,0,2.9],c="ffe0b8",e=5.0,r=11,ang=27,a=.8,aa=.7,s=True,blur=.5,bias=.12,nb=3.,id='doorlamp'),
   dict(t='spot',pos=[-1.9,4.6,-8.2],to=[.2,0,-4.6],c=gold,e=4.2,r=9.5,ang=40,a=.9,aa=.8,s=True,blur=.6,bias=.05,nb=2.,id='altarglow'),
   dict(t='omni',pos=[-1.62,.75,-7.95],c=gold,e=.9,r=3.4,a=1.5,id='c1'),dict(t='omni',pos=[1.66,.8,-7.95],c=gold,e=.9,r=3.4,a=1.5,id='c2'),
   dict(t='omni',pos=[1.02,.55,-4.0],c=gold,e=.75,r=2.4,a=1.5,id='c3'),dict(t='omni',pos=[-1.05,.5,-2.15],c=gold,e=.7,r=2.2,a=1.5,id='c4'),dict(t='omni',pos=[-1.25,.6,-5.8],c=gold,e=.7,r=2.3,a=1.5,id='c5')]
L.append(dict(t='omni',pos=[-1.2,2.9,1.6],c='e9dccb',e=(1.35 if len(sys.argv)>1 and sys.argv[1]=='cain_play' else .8),r=5.,a=.7,id='herolight',hero='cain'))
H=dict(rim=(.8 if len(sys.argv)>1 and sys.argv[1]=='cain_play' else .4),rim_c="b9c2d6",amb=.34,amb_up="b8b2ac",amb_dn="2a221e",gain=1.0)
cfg=dict(name=sys.argv[2] if len(sys.argv)>2 else 'pw',env=dict(bg="07080b",glow=.45,thr=.9),room=R,people=[dict(id='cain',meshes=(sys.argv[1].split(',') if len(sys.argv)>1 else ['cain','cain_head']),pos=[0,0,3.2],yaw=0,clip='Idle',t=.3,p=H)],lights=L,shots=[
 dict(name='g_door',size=[720,1280],fov=45,game=[0,0,3.2]),
 dict(name='g_mid',size=[720,1280],fov=45,game=[0,0,-2.4],move=dict(cain=[0.05,0,-2.4,160]),pose=dict(cain=['Walk',.25])),
 dict(name='g_altar',size=[720,1280],fov=45,game=[0,0,-5.6],move=dict(cain=[-.1,0,-5.4,30]),pose=dict(cain=['Punch_Cross',.35])),
 dict(name='near',size=[900,1400],fov=36,pos=[-.95,1.40,-.35],to=[.10,.93,-4.1],move=dict(cain=[.15,0,-4.0,-14]),pose=dict(cain=['Idle',.3,{"Head":[-8,0,0]}])),
 dict(name='bust',size=[900,1000],fov=30,pos=[-.50,1.66,-2.75],to=[.12,1.60,-4.0],move=dict(cain=[.15,0,-4.0,-14]),pose=dict(cain=['Idle',.3,{"Head":[-9,0,0]}])),
 dict(name='nave',size=[1280,900],fov=52,pos=[0,2.0,6.8],to=[0,1.2,-4],move=dict(cain=[0,0,1.6,180]),pose=dict(cain=['Idle',.3]))])
cfg['shots']+=[dict(name='g_side',size=[720,1280],fov=45,game=[2.9,0,5.3],move=dict(cain=[2.6,0,5.6,60]),pose=dict(cain=['Idle',.6])),dict(name='sil',size=[390,693],fov=45,game=[0,0,-2.4],move=dict(cain=[0.05,0,-2.4,160]),pose=dict(cain=['Walk',.25])),dict(name='sil0',size=[390,693],fov=45,game=[0,0,-2.4],hide=['cain']),dict(name='sil2',size=[390,693],fov=45,game=[0,0,3.2],move=dict(cain=[0,0,3.2,0]),pose=dict(cain=['Idle',.3])),dict(name='sil20',size=[390,693],fov=45,game=[0,0,3.2],hide=['cain'])]
cfg['clip']=dict(size=[720,1280],fps=24,segs=[dict(clip='Idle',a=[0,0,5],b=[0,0,5],y=[0,0],d=1.0),dict(clip='Walk',a=[0,0,5],b=[0,0,-1.6],y=[0,180],d=4.4),dict(clip='Jog_Fwd',a=[0,0,-1.6],b=[0,0,-5.6],y=[180,180],d=1.15),dict(clip='Punch_Jab',a=[0,0,-5.6],b=[0,0,-5.6],y=[180,150],d=.75,loop=False),dict(clip='Punch_Cross',a=[0,0,-5.6],b=[0,0,-5.6],y=[150,120],d=.85,loop=False),dict(clip='Idle',a=[0,0,-5.6],b=[0,0,-5.6],y=[120,20],d=1.6)])
json.dump(cfg,open('/home/user/work/look/'+cfg['name']+'.json','w'))
