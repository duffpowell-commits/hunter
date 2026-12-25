import sys
from PIL import Image
# sh.py out h  row1a,row1b row2a...
out,h=sys.argv[1],int(sys.argv[2]);R=[]
for a in sys.argv[3:]:
    R.append([(lambda i:i.resize((int(i.width*h/i.height),h),Image.LANCZOS))(Image.open(f'/home/user/work/out/{n}.png').convert('RGB')) for n in a.split(',')])
W=max(sum(i.width for i in r) for r in R);o=Image.new('RGB',(W,h*len(R)),(226,)*3)
for k,r in enumerate(R):
    x=0
    for i in r:o.paste(i,(x,k*h));x+=i.width
o.save('/home/user/work/out/'+out);print(o.size)
