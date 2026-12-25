from PIL import Image,ImageDraw,ImageFont
f=ImageFont.truetype(__import__('matplotlib').get_data_path()+'/fonts/ttf/DejaVuSans-Bold.ttf',26);O='/home/user/work/out/'
S=Image.open('/home/user/work/sheet_v5.png').convert('RGB');NM=dict(cain='Human',trans='Transition',demon='True demon',brk='Emotional break')
def lab(im,t,h=44):o=Image.new('RGB',(im.width,im.height+h),(20,18,18));o.paste(im,(0,h));ImageDraw.Draw(o).text((10,6),t,font=f,fill=(235,225,210));return o
def row(L,g=6):o=Image.new('RGB',(sum(i.width+g for i in L)-g,max(i.height for i in L)),(20,18,18));x=0;[(o.paste(i,(sum(j.width+g for j in L[:k]),0))) for k,i in enumerate(L)];return o
def col(L,g=6):o=Image.new('RGB',(max(i.width for i in L),sum(i.height+g for i in L)-g),(20,18,18));[(o.paste(i,(0,sum(j.height+g for j in L[:k])))) for k,i in enumerate(L)];return o
def fit(i,h):return i.resize((int(i.width*h/i.height),h),Image.LANCZOS)
# Vig's drawing above, 3D below
bx=dict(trans=(575,20,800,830),demon=(785,0,1135,830),brk=(1125,0,1670,830));cells=[]
for k in('trans','demon','brk'):
    d=fit(S.crop(bx[k]),760);g=Image.open(O+f'fm_{k}_std.png').convert('RGB');w=max(d.width,dict(trans=420,demon=470,brk=640)[k]);a=Image.new('RGB',(w,760),S.getpixel((900,20)));a.paste(d,((w-d.width)//2,0));g=fit(g,860);b=Image.new('RGB',(w,760),g.getpixel((3,3)));b.paste(g,((w-g.width)//2,-75));cells.append(col([lab(a,"Vig's "+NM[k].lower()),lab(b,'3D')]))
row(cells).save(O+'cain-forms-beside-vigs-drawing.jpg',quality=92)
col([row([lab(fit(Image.open(O+f'fm_{k}_{n}.png').convert('RGB'),520),f'{NM[k]}' if i==0 else dict(back='Back',walk='Walking',punch='Punch')[n]) for i,n in enumerate(('side','back','walk','punch'))]) for k in('trans','demon','brk')]).save(O+'cain-forms-moving.jpg',quality=91)
row([lab(fit(Image.open(O+f'fm_{k}_head.png').convert('RGB'),760),NM[k]+(', new curls' if k=='cain' else '')) for k in('cain','trans','demon','brk')]).save(O+'cain-forms-close-up.jpg',quality=92)
c=[lab(Image.open(O+(f'gn_{k}.png' if k in('demon','brk') else f'fw_{k}.png')).convert('RGB').resize((1280,720),Image.LANCZOS),NM[k]) for k in('cain','trans','demon','brk')];col([row(c[:2]),row(c[2:])]).save(O+'cain-forms-in-the-pews.jpg',quality=92)
# third pass: teeth and eyes. before2 = the version Duff sent back
B=O+'before2/';g=lambda n:Image.open(n).convert('RGB');R=[]
for k in('demon','brk'):
    d=fit(S.crop(bx[k]),900);w=dict(demon=(120,780),brk=(30,870))[k];a=fit(g(B+f'fm_{k}_std.png').crop((w[0],0,w[1],1150)),900);b=fit(g(O+f'fm_{k}_std.png').crop((w[0],0,w[1],1150)),900);R.append(row([lab(d,"Vig's "+NM[k].lower()),lab(a,'Before'),lab(b,'Now')]))
col(R).save(O+'cain-eyes-and-teeth-beside-vigs-drawing.jpg',quality=92)
R=[]
for k in('demon','brk'):R.append(row([lab(g(O+f'gp_{k}.png').crop((740,280,1240,780)),NM[k]+', before',38),lab(g(O+f'gn_{k}.png').crop((740,280,1240,780)),'Now',38)]))
col(R).save(O+'cain-eyes-and-teeth-phone-size.png')
row([lab(fit(g(O+f'fm_{k}_head.png'),900),NM[k]) for k in('demon','brk')]).save(O+'cain-eyes-and-teeth-close-up.jpg',quality=92)
