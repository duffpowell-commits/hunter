import sys,os;sys.path.insert(0,'/home/user/work/cut');from up import run
from PIL import Image
D='/mnt/project-files/hunter/cain-restart/';W='/home/user/work/cut/models/x4plus.pth'
n,k=sys.argv[1],sys.argv[2]
im=Image.open(D+f'for-3d-{n}.png').convert('RGB')          # 1536 sq, 1400 px = 1.85 m, feet at y 1468
box=(560,60,976,476) if k=='head' else (430,60,1106,1480);c=im.crop(box);run(c,W,23,tile=160).save(f'{n}_{k}.png');print(n,k,c.size)
