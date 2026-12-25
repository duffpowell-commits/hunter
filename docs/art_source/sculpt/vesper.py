"""python3 vesper.py body|head|play|halo -> ../drop/out/vesper*.glb   Brother Vesper Lyle on the game's 65 bones"""
from vesperbody import *
KH=('skin','neck','ear','hair')
def bundle(close):
    L=vhead(close)+vsuit(close)
    for e in L:e['proj']=False
    return L
j=sys.argv[1]
if j=='halo':bake('vesper_halo',halo(),512)
elif j=='play':bake('vesper_play',bundle(False),1024)
else:L=bundle(True);bake('vesper_head' if j=='head' else 'vesper',[e for e in L if ((e['k'] in KH))==(j=='head')],2048,L,3,2048 if j=='head' else 1024)
