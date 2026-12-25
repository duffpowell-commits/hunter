"""python3 price.py body|head|play|horns|case -> ../drop/out/price*.glb   Samael Price on the game's 65 bones, Cain's bone lengths"""
from pricehead import *
from pricebody import suit,box_case
KH=('skin','neck','ear','hair')
def bundle(close):
    L=head_(close)+suit(close)
    for e in L:e['proj']=False
    return L
def horns(L=None):
    """two long horns, only ever seen as a shadow until the fight turns"""
    o=[]
    for s in(1,-1):
        p=[(s*11,-38,16),(s*19,-52,10),(s*34,-64,14),(s*48,-81,26),(s*50,-102,33),(s*42,-122,24)];v,f,N,c,lo=horn(p,[10.,9.8,8.4,6.4,3.8,.3],15,(150,14),(26,7),seed=3+s);o.append(E('horn',v,f,N,c,0,lo,W=one('Head'),proj=False,rough=.6,soft=0.,scale=1.2,keep=True))
    return o
if __name__=='__main__':
    j=sys.argv[1]
    if j=='horns':bake('price_horns',horns(),512)
    elif j=='case':bake('price_case',box_case(),512)
    elif j=='play':bake('price_play',bundle(False),1024)
    else:
        L=bundle(True);bake('price_head' if j=='head' else 'price',[e for e in L if ((e['k'] in KH))==(j=='head')],2048,L,3,2048 if j=='head' else 1024)
