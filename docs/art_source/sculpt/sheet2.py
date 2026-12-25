from PIL import Image,ImageDraw,ImageFont
f=ImageFont.truetype(__import__('matplotlib').get_data_path()+'/fonts/ttf/DejaVuSans-Bold.ttf',26)
def sheet(cells,h,out,rows=1,crop=None):
    per=-(-len(cells)//rows);R=[]
    for r in range(rows):
        c=[]
        for t,n in cells[r*per:(r+1)*per]:
            i=Image.open(f'out/{n}.png').convert('RGB');i=i.crop(crop) if crop else i;c.append((t,i.resize((int(i.width*h/i.height),h),Image.LANCZOS)))
        w=sum(i.width+6 for _,i in c)-6;o=Image.new('RGB',(w,h+44),(20,18,18));d=ImageDraw.Draw(o);x=0
        for t,i in c:o.paste(i,(x,44));d.text((x+10,6),t,font=f,fill=(235,225,210));x+=i.width+6
        R.append(o)
    W=max(o.width for o in R);s=Image.new('RGB',(W,sum(o.height for o in R)),(20,18,18));y=0
    for o in R:s.paste(o,(0,y));y+=o.height
    s.save('out/'+out,quality=92);print(out,s.size)
sheet([('Standing','cl_idle'),('Walking','cl_walk'),('Walking, back','mv_walkb'),('Running','cl_jog'),('Running, back','mv_jogb'),('Punch','cl_punch'),('Sneaking','mv_crw'),('Crouching','cl_crouch')],760,'cain-3d-moving.jpg',2)
sheet([('Close up, church light','pw_bust'),('Full body','pw_near'),('In play, mid aisle','pg_g_mid'),('In play, by the door','pg_g_door')],1100,'cain-3d-in-the-pews.jpg')
