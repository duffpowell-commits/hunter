#!/usr/bin/env python3
"""The game's own lettering (Duff picked it Dec 30 2026: a mix of contract pen, black letter and brush, "More pen").

Every letter is drawn here, stroke by stroke, with a slanted pen: no outline comes from any font.
Writes assets/fonts/owed_pen.ttf (capitals, numbers, a few signs; small letters print as capitals),
assets/art/ui/title.png (the title on its own flourish) and, given the Grenze source file, the small text font.

    python3 -m pip install fonttools scikit-image scipy numpy pillow
    python3 tools/gen_lettering.py [Grenze[wght].ttf]      # https://github.com/google/fonts/tree/main/ofl/grenze
"""
import math
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

ROOT = Path(__file__).resolve().parent.parent
PEN=dict(nib=.20,ang=43,thin=.02,slant=.0,dry=0,swell=.10,thorn=1.05,rough=.4,fine=.1)
C=520; P=200                       # cap height px, padding
def S(x,y0=.05,y1=.95,h=1,f=1,lean=0):
    r=[('l',[(x+lean,y0),(x-lean*.3,y1)],1,1)]
    if h: r.append(('d',[(x-.105,y0+.0),(x+.07,y0+.085)]))
    if f: r.append(('d',[(x-.07,y1-.075),(x+.105,y1+.015)]))
    return r
def T(x,y,dx,dy): return [('t',[(x,y),(x+dx,y+dy)])]     # thorn
c=lambda p,a=1,b=1:('c',p,a,b); l=lambda p,a=1,b=1:('l',p,a,b)
O=[c([(.36,.02),(.13,.17),(.10,.5),(.14,.80),(.36,.98)]),c([(.24,.05),(.46,.13),(.55,.42),(.52,.74),(.30,.98)])]
CC=[c([(.36,.03),(.14,.17),(.10,.5),(.15,.80),(.34,.965),(.52,.84)],1,.5),c([(.24,.055),(.36,.06),(.50,.15)],.9,1)]
B1=c([(.02,.06),(.26,.045),(.46,.16),(.42,.38),(.16,.49)],.8,.7)
G={
'A':([l([(.33,.03),(.20,.5),(.03,.96)],.9,.8),l([(.26,.0),(.40,.5),(.55,.95)],1,1),l([(.10,.66),(.44,.62)],.8,.8),('d',[(.49,.88),(.64,.99)]),('d',[(-.05,.90),(.09,.99)])]+T(.24,.02,-.13,.03),.60),
'B':(S(.14)+[B1,c([(.16,.47),(.42,.50),(.55,.70),(.46,.90),(.04,.95)],.8,.7)],.60),
'C':(CC,.54),
'D':(S(.15)+[c([(.0,.07),(.30,.045),(.54,.24),(.56,.60),(.42,.88),(.06,.955)],.8,.7)],.64),
'E':([c([(.36,.03),(.15,.16),(.10,.5),(.15,.80),(.34,.965),(.51,.86)],1,.45),c([(.24,.055),(.36,.055),(.48,.13)],.9,1),l([(.12,.50),(.43,.455)],.9,.9)]+T(.41,.44,.06,.10),.54),
'F':(S(.15,h=0)+[c([(-.03,.12),(.12,.05),(.34,.09),(.52,.03)],.8,.9),l([(.15,.49),(.42,.45)],.8,.9)]+T(.50,.03,.0,.14)+T(.40,.44,.05,.10),.52),
'G':(CC[:1]+[c([(.24,.055),(.36,.06),(.50,.15)],.9,1),l([(.51,.56),(.50,.92)],1,1),l([(.33,.57),(.58,.53)],.7,.8)],.60),
'H':(S(.14)+S(.54)+[l([(.14,.52),(.54,.475)],.9,.9)]+T(.10,.50,-.09,.05),.68),
'I':(S(.14)+T(.11,.50,-.09,.05),.28),
'J':([c([(.33,.05),(.34,.45),(.31,.80),(.17,.99),(-.02,.93)],1,.6),('d',[(.22,.035),(.40,.15)])],.46),
'K':(S(.14)+[l([(.55,.04),(.35,.33),(.17,.50)],1,.8),l([(.22,.44),(.38,.68),(.56,.95)],.9,1),('d',[(.50,.88),(.66,.99)])]+T(.56,.03,.05,.09),.66),
'L':(S(.14,f=0)+[c([(.07,.92),(.20,.96),(.36,.965),(.52,.82)],.9,.5)]+T(.11,.50,-.09,.05),.50),
'M':(S(.12)+S(.76)+[l([(.13,.03),(.42,.74)],.9,.7),l([(.42,.76),(.73,.05)],.8,.9)],.90),
'N':(S(.12)+[l([(.10,.02),(.60,.95)],.92,.85),l([(.61,.05),(.61,.93)],.70,.70),('d',[(.52,.035),(.68,.13)])]+T(.09,.50,-.09,.05),.75),
'O':(O,.64),
'P':(S(.14)+[c([(.02,.06),(.28,.045),(.50,.17),(.47,.42),(.18,.55)],.8,.7)],.54),
'Q':(O+[l([(.32,.76),(.46,.92),(.64,1.10)],.9,.5)],.64),
'R':(S(.14)+[B1,l([(.20,.47),(.36,.68),(.52,.94)],.9,1),('d',[(.47,.88),(.63,.99)])],.60),
'S':([c([(.46,.14),(.33,.035),(.14,.14),(.16,.36),(.40,.56),(.49,.76),(.32,.96),(.05,.87)],.9,.7)]+T(.46,.10,.03,.15)+T(.05,.90,-.02,-.16),.52),
'T':([c([(-.02,.13),(.12,.045),(.36,.10),(.60,.03)],.8,.9)]+S(.30,.08,h=0)+T(.0,.11,.0,.13)+T(.58,.03,.02,.14)+T(.27,.52,-.09,.05),.58),
'U':([c([(.13,.05),(.12,.45),(.15,.78),(.32,.965),(.50,.84)],1,.6),('d',[(.045,.035),(.19,.15)])]+S(.53)+T(.10,.48,-.09,.05),.68),
'V':([c([(.11,.05),(.19,.45),(.33,.96)],1.05,.85),('d',[(.02,.035),(.18,.13)]),c([(.33,.96),(.47,.60),(.52,.26),(.48,.04)],.7,.95)]+T(.49,.04,-.10,.05),.60),
'W':([c([(.10,.05),(.16,.45),(.28,.95)],.95,.75),('d',[(.01,.035),(.17,.13)]),l([(.28,.95),(.47,.12)],.65,.75),c([(.47,.10),(.54,.45),(.66,.95)],.95,.75),c([(.66,.95),(.81,.60),(.87,.26),(.83,.04)],.65,.95)]+T(.84,.04,-.10,.05),.95),
'X':([l([(.09,.05),(.30,.48),(.53,.95)],1,1),l([(.53,.05),(.32,.45),(.07,.95)],.9,.9),('d',[(.02,.035),(.17,.13)]),('d',[(.47,.88),(.62,.99)])],.62),
'Y':([c([(.10,.05),(.17,.32),(.31,.53)],1,.9),('d',[(.01,.035),(.17,.13)]),c([(.55,.04),(.49,.30),(.31,.55)],.95,.8),l([(.31,.48),(.31,.94)],1,1),('d',[(.25,.87),(.39,.99)])]+T(.55,.03,.05,.09),.60),
'Z':([c([(.03,.13),(.14,.05),(.32,.09),(.51,.05)],.8,.9),l([(.50,.07),(.28,.50),(.06,.93)],.9,.9),c([(.03,.93),(.20,.90),(.36,.97),(.54,.85)],.9,.5),l([(.15,.52),(.42,.47)],.5,.5)],.56),
'0':(O,.60),
'1':(S(.20)+T(.14,.05,-.13,.10),.36),
'2':([c([(.07,.22),(.20,.05),(.42,.11),(.44,.36),(.25,.66),(.05,.93)],.8,.8),c([(.03,.93),(.20,.90),(.36,.97),(.52,.85)],.9,.5)],.54),
'3':([c([(.06,.14),(.24,.04),(.42,.15),(.36,.38),(.18,.48)],.8,.7),c([(.18,.47),(.42,.55),(.47,.76),(.32,.96),(.03,.88)],.8,.7)],.52),
'4':([l([(.33,.03),(.18,.36),(.03,.67)],.8,.8),l([(.03,.68),(.54,.64)],.9,.9)]+S(.38,.30,h=0),.56),
'5':([l([(.13,.07),(.12,.44)],.8,.8),l([(.10,.08),(.46,.06)],.9,.9),c([(.10,.44),(.34,.41),(.48,.60),(.40,.88),(.04,.92)],.8,.7)],.52),
'6':([c([(.44,.05),(.20,.20),(.10,.55),(.16,.84),(.32,.97)],.8,1),c([(.14,.52),(.34,.44),(.49,.62),(.46,.85),(.28,.97)],.8,.9)],.54),
'7':([c([(.02,.14),(.13,.05),(.32,.10),(.49,.04)],.8,.9),l([(.49,.06),(.32,.45),(.22,.96)],.9,1)],.50),
'8':([c([(.30,.03),(.12,.16),(.18,.38),(.40,.55),(.47,.78),(.28,.97)],.9,.9),c([(.26,.04),(.45,.15),(.38,.38),(.16,.55),(.10,.78),(.30,.97)],.8,.9)],.54),
'9':([c([(.26,.03),(.09,.16),(.12,.40),(.28,.54),(.44,.44)],1,.7),c([(.24,.04),(.44,.14),(.48,.45),(.38,.78),(.12,.97)],.8,.7)],.54),
'!':([l([(.15,.02),(.13,.66)],1.15,.45),('d',[(.06,.85),(.20,.98)])],.28),
"'":([l([(.11,.0),(.08,.24)],.9,.3)],.20),
'.':([('d',[(.03,.86),(.17,.98)])],.22),
',':([('d',[(.03,.86),(.17,.98)]),l([(.13,.93),(.05,1.14)],.6,.2)],.22),
':':([('d',[(.03,.36),(.17,.48)]),('d',[(.03,.84),(.17,.96)])],.22),
'-':([l([(.04,.55),(.30,.51)],.9,.9)],.34),
'+':([l([(.04,.55),(.46,.52)],.9,.9),l([(.25,.30),(.25,.78)],.8,.8)],.50),
"?":([c([(.07,.20),(.20,.05),(.41,.12),(.42,.32),(.24,.47),(.23,.66)],.9,.7),('d',[(.17,.85),(.31,.98)])],.48),
'(':([c([(.26,-.02),(.10,.25),(.09,.70),(.25,1.04)],.7,.7)],.28),
')':([c([(.05,-.02),(.21,.25),(.20,.70),(.04,1.04)],.7,.7)],.28),
'&':([c([(.56,.96),(.34,.66),(.17,.32),(.20,.08),(.36,.05),(.40,.22),(.26,.42),(.08,.66),(.12,.90),(.32,.97),(.50,.80),(.55,.58)],.75,.55)],.64),
'/':([l([(.36,.0),(.02,1.0)],.8,.8)],.40),
'\u2014':([l([(.04,.55),(.62,.50)],.9,.9)],.66),
'\u00b7':([('d',[(.03,.42),(.17,.55)])],.22),
}
def cat(p,n=60):
    p=np.array(p,float)
    if len(p)==2: t=np.linspace(0,1,n)[:,None]; return p[0]*(1-t)+p[1]*t
    q=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]]); o=[]
    for i in range(1,len(q)-2):
        t=np.linspace(0,1,n//2,endpoint=i==len(q)-3)[:,None]; a,b,d,e=q[i-1:i+3]
        o.append(.5*((2*b)+(d-a)*t+(2*a-5*b+4*d-e)*t**2+(3*b-a-3*d+e)*t**3))
    return np.vstack(o)
def glyph(ch,v):
    """v: nib, ang, thin, slant, dry, swell, thorn, rough, seed"""
    st,w=G[ch]; W=int((w+.1)*C)+2*P; H=int(C*1.3)+2*P; im=Image.new('L',(W,H),0); d=ImageDraw.Draw(im)
    rng=np.random.default_rng(zlib.crc32(ch.encode())+v.get('seed',0)); N0=v['nib']*C
    def px(p): return np.array([P+p[...,0]*C,P+p[...,1]*C]).T
    for s in st:
        k=s[0]
        if k=='t':
            a,b=map(np.array,s[1]); q=px(np.array([a,b])); u=q[1]-q[0]; u=u*v['thorn']*(1 if v['dry']<1 else .8); n=np.array([-u[1],u[0]])/np.hypot(*u)*N0*.30
            d.polygon([tuple(q[0]+n),tuple(q[0]+u),tuple(q[0]-n)],fill=255); continue
        pts=px(cat(s[1],60 if ch!='~' else 700)); a,b=(s[2],s[3]) if k!='d' else (1,1); n=len(pts); t=np.linspace(0,1,n)
        press=a*(1-t)+b*t
        if k!='d': press=press*(np.sin(np.pi*np.clip(t*.93+.05,0,1))**.7*1.5 if ch=='~' else 1)*(1+v['swell']*(np.cos(2*np.pi*t)*.5-.1))
        N=N0*press*(.78 if k=='d' else 1); ang=math.radians(v['ang']); e=np.array([math.cos(ang),-math.sin(ang)])
        # nib = bristles, so the end of a stroke can break up like a dry brush
        K=1 if v['dry']==0 or k=='d' else (22 if ch!='~' else 12)
        L=np.hypot(*np.diff(pts,axis=0).T).sum()/C
        r=max(1.,v['thin']*C/2)
        for j in range(K):
            u0,u1=(-.5+j/K,-.5+(j+1)/K+.004); stop=n; gaps=np.zeros(n,bool)
            if K>1 and L>.3:
                x=rng.random(); stop=int(n*(1+.05*v['dry']-v['dry']*.20*x**1.6)) 
                if rng.random()<.45*v['dry']:
                    g0=rng.uniform(.52,.9); g1=g0+rng.uniform(.08,.35); gaps=(t>g0)&(t<g1)
            for i in range(min(n,max(2,stop))-1):
                if gaps[i]: continue
                A,B=pts[i],pts[i+1]
                d.polygon([tuple(A+e*N[i]*u0),tuple(A+e*N[i]*u1),tuple(B+e*N[i+1]*u1),tuple(B+e*N[i+1]*u0)],fill=255)
            if K==1 or j in(K//3,2*K//3):
                for i in range(0,min(n,max(2,stop)),1):
                    if not gaps[i]: x,y=pts[i]+e*N[i]*(u0+u1)/2*(K>1); d.ellipse((x-r,y-r,x+r,y+r),fill=255)
    a=np.asarray(im,float)/255
    # rough paper edge
    if v['rough']:
        nz=lambda s,sd: nd.gaussian_filter(np.random.default_rng(sd).normal(size=a.shape),s)*s*3.5
        sd=zlib.crc32(ch.encode()); dy=nz(14,sd)+nz(4,sd+1)*v.get('fine',.5); dx=nz(14,sd+2)+nz(4,sd+3)*v.get('fine',.5)
        yy,xx=np.mgrid[:a.shape[0],:a.shape[1]]; a=nd.map_coordinates(a,[yy+dy*v['rough'],xx+dx*v['rough']],order=1)
    s=v['slant']
    a=nd.affine_transform(a,np.array([[1,0],[s,1]]),offset=[0,-s*(P+C)],order=1)
    return nd.gaussian_filter(a,1.6),w
def line(text,v,track=.075,sp=.30):
    x=0; parts=[]
    for ch in text:
        if ch==' ': x+=int(sp*C); continue
        a,w=glyph(ch,v); parts.append((x,a)); x+=int((w+track)*C)
    H=parts[0][1].shape[0]; W=x+2*P; o=np.zeros((H,W+100))
    for x0,a in parts: o[:,x0:x0+a.shape[1]]=np.maximum(o[:,x0:x0+a.shape[1]],a[:, :o.shape[1]-x0])
    return o


def font():
    from fontTools.fontBuilder import FontBuilder
    from fontTools.pens.ttGlyphPen import TTGlyphPen
    from skimage.measure import approximate_polygon, find_contours
    U=700/C; EM=870                    # 870, not 1000: as wide as the font it replaces, so the same sizes still fit
    names=['.notdef','space']; cmap={32:'space'}; gl={}; adv={'.notdef':(500,0),'space':(300,0)}
    pen=TTGlyphPen(None); gl['.notdef']=pen.glyph(); gl['space']=TTGlyphPen(None).glyph()
    for ch in G:
        a,w=glyph(ch,PEN); a=np.pad(a,2); n='u%04X'%ord(ch); pen=TTGlyphPen(None); xmin=9999
        for q in find_contours(a,.5):
            A=.5*np.sum(q[:-1,1]*q[1:,0]-q[1:,1]*q[:-1,0])
            if abs(A)<40: continue
            q=approximate_polygon(q,.8)[:-1]
            if len(q)<3: continue
            pts=[(round((x-2-P)*U),round((P+C-(y-2))*U)) for y,x in q]
            xmin=min(xmin,min(p[0] for p in pts)); pen.moveTo(pts[0]); [pen.lineTo(p) for p in pts[1:]]; pen.closePath()
        gl[n]=pen.glyph(); names.append(n); cmap[ord(ch)]=n; cmap[ord(ch.lower())]=n; adv[n]=(round((w+.085)*700),xmin)
    cmap[0x2019]=cmap[ord("'")]          # a curly apostrophe prints as the straight one
    fb=FontBuilder(EM,isTTF=True); fb.setupGlyphOrder(names); fb.setupCharacterMap(cmap); fb.setupGlyf(gl)
    fb.setupHorizontalMetrics(adv); fb.setupHorizontalHeader(ascent=850,descent=-270)
    fb.setupNameTable({'familyName':'Owed Pen','styleName':'Regular','copyright':'Drawn for The Devil You Owe, 3i\'d Fox Studios, 2026'}); fb.setupOS2(sTypoAscender=850,sTypoDescender=-270,usWinAscent=900,usWinDescent=300); fb.setupPost()
    fb.font['head'].created = fb.font['head'].modified = 0
    fb.font.recalcTimestamp = False
    fb.save(ROOT/'assets/fonts/owed_pen.ttf')


def title():
    G['~']=([c([(3.40,.0),(3.46,.17),(3.10,.26),(2.1,.19),(1.0,.21),(.02,.37)],1,1)],3.5)
    v=PEN
    def word(t,sc,tr=.075):
        o=line(t,v,tr); return nd.zoom(o,sc,order=1) if sc!=1 else o
    H,W=1900,3300; m=np.zeros((H,W))
    def put(a,x,y,sc):         # x,y = left edge and top of the capitals
        x=int(x+300-P*sc); y=int(y+250-P*sc); h=min(a.shape[0],H-y); w=min(a.shape[1],W-x); m[y:y+h,x:x+w]=np.maximum(m[y:y+h,x:x+w],a[:h,:w])
    s=1.12
    put(word('THE',.47),-35,135,.47)
    put(word('DEVIL',s),520,150,s)
    f,_=glyph('~',{**v,'nib':v['nib']*.66,'slant':0,'rough':v['rough']*.7}); 
    D=nd.zoom(f,1.02,order=1); put(D,430,150+C*s-20,1.02)
    put(word('YOU OWE',.74),660,150+C*s+165,.74)
    save(m, 'title.png', 1200)
    # The same pen stroke by itself, for under the introduction's lines.
    save(np.pad(f, 120), 'flourish.png', 700)


def save(m, name, width):
    """The paint: gold going down to rust, a little shade inside each stroke, solid black behind."""
    ys,xs=np.where(m>.5); y0,y1,x0,x1=ys.min()-60,ys.max()+90,xs.min()-60,xs.max()+90; m=np.clip(m[y0:y1,x0:x1],0,1)
    h,w=m.shape; yy=np.linspace(0,1,h)[:,None]
    nz=nd.gaussian_filter(np.random.default_rng(4).normal(size=m.shape),[5,40]); nz/=nz.std()
    top,bot=np.array([240,176,78.]),np.array([186,104,38.]); t=np.clip(yy*.9+nz*.06,0,1)[...,None]; col=top*(1-t)+bot*t
    # matte lower-right shade inside the strokes, as the paint has
    inner=np.clip(m-np.roll(m,(-7,-7),(0,1)),0,1)[...,None]; col=col*(1-inner*.26)
    sh=np.clip(nd.gaussian_filter(np.roll(m,(20,16),(0,1)),2)*1.6+nd.grey_dilation(m,size=(17,17)),0,1)
    soft=np.clip(nd.gaussian_filter(m,45)*1.2,0,.55)
    A=np.maximum(np.maximum(sh,soft),m); rgb=col*m[...,None]+np.array([10,7,6])*(1-m[...,None])
    im=Image.fromarray(np.dstack([rgb,A*255]).clip(0,255).astype('uint8'),'RGBA'); im=im.resize((width,int(width*h/w)),Image.LANCZOS); im.save(ROOT/'assets/art/ui'/name,optimize=True)


def small_text(src):
    """Grenze at one weight, cut to the letters the game can show, and grown a little: its letters run small."""
    from fontTools import subset
    from fontTools.ttLib import TTFont
    from fontTools.varLib.instancer import instantiateVariableFont
    f = instantiateVariableFont(TTFont(src, recalcTimestamp=False), {"wght": 620})
    # Its own numbers hang at different heights. Even, equally wide ones go in their place (Duff: plain HP numbers).
    swaps = {}
    for tag in ("lnum", "tnum"):
        for rec in f["GSUB"].table.FeatureList.FeatureRecord:
            if rec.FeatureTag == tag:
                for n in rec.Feature.LookupListIndex:
                    for st in f["GSUB"].table.LookupList.Lookup[n].SubTable:
                        swaps.setdefault(tag, {}).update(getattr(getattr(st, "ExtSubTable", st), "mapping", {}))
    for table in f["cmap"].tables:
        for code, glyph_name in list(table.cmap.items()):
            for tag in ("lnum", "tnum"):
                glyph_name = swaps.get(tag, {}).get(glyph_name, glyph_name)
            table.cmap[code] = glyph_name
    o = subset.Options(layout_features=["kern", "mark", "ccmp"], name_IDs=["*"], notdef_outline=True)
    s = subset.Subsetter(o)
    s.populate(unicodes=[*range(0x20, 0x180), *range(0x2010, 0x2027), 0x2030, 0x2039, 0x203A, 0x20AC, 0x2122])
    s.subset(f)
    f["head"].unitsPerEm = 915
    f["hhea"].ascent, f["hhea"].descent = 925, -315
    o2 = f["OS/2"]
    o2.sTypoAscender, o2.sTypoDescender, o2.sTypoLineGap, o2.usWinAscent, o2.usWinDescent = 925, -315, 0, 1000, 340
    f.save(ROOT / "assets/fonts/text_grenze.ttf")


if __name__ == "__main__":
    font()
    title()
    if len(sys.argv) > 1:
        small_text(sys.argv[1])
