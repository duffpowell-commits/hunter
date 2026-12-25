"""Writes data/rooms/<realm>.json for the five 18 m realms. python3 rooms.py <repo>"""
import json,sys
R=sys.argv[1]; C=[-7.5,-4.5,-1.5,1.5,4.5,7.5]; p=lambda mesh,at,**k: dict(mesh=mesh,at=at,**k)
def shell(wall_amb,sx=9.,deep=-1.5,fpaint={}):
    fl=[[x,0,z] for z in C for x in C]; worse=lambda a: a[2]<deep
    side=[[-sx,0,z,90] for z in C]+[[sx,0,z,-90] for z in C]; far=[[x,0,-9.,0] for x in C]; wp=dict(amb=wall_amb)
    return [p('floor',[a for a in fl if a[2]>deep],chunk=6.0,**fpaint),p('floore',[a for a in fl if a[2]==deep],chunk=6.0,**fpaint),p('floorb',[a for a in fl if worse(a)],chunk=6.0,**fpaint),
            p('wall',[a for a in side if a[2]>deep],paint=wp),p('wallb',[a for a in side if a[2]<=deep]+far,paint=wp),p('low',[[x,0,9.3,0] for x in C])]
moon=lambda col,e,at=(5,9,6): dict(kind='moon',at=list(at),to=[0,0,0],color=col,energy=e,shadow=True,range=22)
g=lambda x,y,z,c,e,r,**k: dict(kind='glow',at=[x,y,z],color=c,energy=e,range=r,**k)
def out(id,why,bg,amb,paint,pieces,lights): json.dump(dict(_why=why+' Looks only: the solids live in the arena.',kit=id,background=bg,ambient=amb,paint=paint,pieces=pieces,lights=lights),open(R+'/data/rooms/%s.json'%id,'w'),indent=1)
CR='ff4a62'
out('casino',"The Cellar Casino, painted (Dec 23 2026): a bar's brick cellar at the door, crimson velvet where Gus sits. Keeps the crimson neon Duff approved on Nov 27.",'0a0608','6b5560',dict(amb=.42,amb_up='a08a94',amb_dn='0c0709'),
 shell(.62,8.7)+[p('neon',[[-8.62,1.62,-4,90],[8.62,1.62,-4,-90],[-8.62,1.62,0,90],[8.62,1.62,0,-90],[-3.0,1.75,-8.92,0],[3.0,1.75,-8.92,0]],paint=dict(amb=1.0,amb_up='ff6a7c',amb_dn='ff6a7c')),
  p('table',[[-4.2,0,4,0],[4.2,0,0,0]],shadow=True),p('roulette',[[4.2,0,4,0],[-4.2,0,0,0]],shadow=True),p('tableb',[[-4.2,0,-4,0],[4.2,0,-4,180]],shadow=True),
  p('roul',[[0,.004,-3.5,0]],paint=dict(amb=.6)),p('mess',[[-2.0,0,2.6,0],[6.9,0,-6.6,80],[-6.8,0,-6.2,200],[2.3,0,6.4,140]])],
 [moon('97a0c4',.8),g(0,3.0,-3.5,'ffb070',2.6,6.0),g(-7.8,1.6,-2.2,CR,1.1,4.4),g(7.8,1.6,-2.2,CR,1.1,4.4),g(0,1.9,-8.2,CR,1.0,4.6),g(-4.2,2.2,4.0,'ffc27a',1.8,4.2),g(4.2,2.2,2.0,'ffc27a',1.8,4.6)])
EM='ff7a30'
out('quarry',"The Quarry, painted (Dec 23 2026): a building site at the gate, living rock with fire under it by the end. Ember used sparingly.",'080706','5c5650',dict(amb=.42,amb_up='9a9aa0',amb_dn='0c0a08'),
 [dict(q,paint=dict(q.get('paint',{}),emit=2.2)) if q['mesh'] in('floorb','floore','wallb') else q for q in shell(.7)]+[p('slab',[[-5.5,0,-1.7,0]],shadow=True),p('slab2',[[5.5,0,1.5,0]],shadow=True),p('pillar',[[-5.1,0,-6.7,0],[5.1,0,-6.7,180]],shadow=True,paint=dict(emit=2.0)),
  p('tracks',[[-1.2,.002,5.2,8]]),p('fissure',[[0,.004,-8.25,0]],paint=dict(emit=3.0)),p('mess',[[-7.4,0,5.6,0],[7.2,0,-1.4,120],[-2.8,0,4.6,250],[7.3,0,7.2,40],[-7.6,0,-4.2,170]])],
 [moon('9fb0d0',.8),g(0,.8,-8.0,EM,3.4,6.5),g(-6.5,1.2,-7.2,EM,1.6,4.0),g(6.8,1.2,-5.0,EM,1.6,4.2),g(-6.0,2.6,6.5,'ffe0a8',2.4,6.0),g(5.0,2.6,5.5,'ffe0a8',1.4,5.0)])
VI='9a70e0'
out('ballroom',"The Ballroom, painted (Dec 23 2026): a grand hotel at the door, its rot behind the dancers. Violet kept low: the old room was too loud (Duff's art direction, Dec 21).",'08070b','625c70',dict(amb=.42,amb_up='948fa8',amb_dn='0b0a0e'),
 shell(.75)+[p('table',[[5.7,0,-2.2,0]],shadow=True),p('tableb',[[-5.7,0,1.8,0]],shadow=True),p('runner',[[0,0,z] for z in(-7.2,-4.2,-1.2,1.8,4.8,7.5)]),p('medal',[[0,.01,0,20]]),p('chandelier',[[-7.7,0,-7.5,30]],shadow=True),
  p('mess',[[-3.0,0,-6.4,0],[4.2,0,4.4,100],[-6.9,0,6.2,210],[6.8,0,-6.6,60]])],
 [moon('a9b0d8',.7),g(5.7,1.9,-2.2,'ffc98a',2.2,4.6),g(-5.7,1.9,1.8,'ffc98a',1.8,4.4),g(-7.8,1.8,5.5,'ffd9a0',1.8,4.4),g(7.8,1.8,5.5,'ffd9a0',1.8,4.4),g(0,2.0,-7.6,VI,2.2,6.0),g(-7.4,1.6,-5.6,VI,1.4,4.4),g(0,1.4,0,'d8ccff',1.2,3.4)])
out('nursery',"The Nursery, painted (Dec 23 2026): a day care at the door, a hive by the end. Yellow kept low: the old room was too loud (Duff's art direction, Dec 21).",'080806','66664f',dict(amb=.42,amb_up='96988a',amb_dn='0c0b07'),
 shell(.7)+[p('crib',[[5.65,0,-2.8,0]],shadow=True),p('cribb',[[-5.65,0,0,0]],shadow=True),p('hive',[[-6.9,0,-6.9,0]],shadow=True),p('pool',[[0,.004,-5.5,0]]),p('mess',[[-3.2,0,4.8,0],[3.6,0,1.6,90],[7.2,0,3.2,200],[-7.2,0,6.6,300]])],
 [moon('a8b4cc',.75),g(-5.6,1.8,-6.0,'e8c25a',2.4,5.0),g(0,1.4,-6.0,'e0b850',2.0,5.0),g(5.6,2.0,-2.8,'ffdca8',1.6,4.4),g(-6.5,2.2,6.0,'ffe6c0',2.0,5.2),g(5.0,2.4,6.0,'ffe6c0',1.6,5.0)])
out('price',"Price & Partners, painted (Dec 23 2026): a law office after hours, then drawers to the ceiling with names on them. Cold white, one dark red runner.",'07090c','6a747f',dict(amb=.45,amb_up='a4b0bf',amb_dn='0a0c0f'),
 shell(.8)+[p('desk',[[0,0,-7.7,0]],shadow=True,paint=dict(amb=.6)),p('cabinet',[[-7.9,0,-1.5,0],[7.9,0,2.5,180]],shadow=True),p('runner',[[0,0,z] for z in(-5.5,-2.5,.5,3.5,6.5)]),p('mess',[[-3.4,0,-5.6,0],[5.2,0,-6.6,130],[-6.0,0,5.6,60],[5.8,0,6.4,240]])],
 [moon('c4d4ea',.95),g(.85,1.6,-7.2,'8fe0b4',1.8,3.2),g(0,3.0,-5.5,'dce6f0',2.0,5.5),g(-5.5,2.8,4.5,'dce6f0',1.6,5.0),g(5.5,2.8,4.5,'dce6f0',1.6,5.0)])
