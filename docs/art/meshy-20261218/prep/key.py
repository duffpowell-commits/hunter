import sys, numpy as np
from PIL import Image
from scipy import ndimage
src, dst, mode = sys.argv[1], sys.argv[2], sys.argv[3]
srcim = Image.open(src)
im = np.asarray(srcim.convert('RGB')).astype(np.float32)
r,g,b = im[...,0], im[...,1], im[...,2]
if mode == 'green':
    spill = g - np.maximum(r, b)              # 255 on pure key
    a = 1.0 - np.clip((spill - 40) / (200 - 40), 0, 1)
    bgmask = spill > 40
elif mode == 'alpha':  # source already ships a clean cutout: keep its own alpha
    a = np.asarray(srcim.convert('RGBA'))[..., 3].astype(np.float32) / 255.0
    bgmask = a < 0.5
else:  # black (unused: border flood eats dark shadows that touch the background)
    lum = np.maximum(np.maximum(r,g),b)
    a = np.clip((lum - 6) / (30 - 6), 0, 1)
    bgmask = lum < 30
# only key regions connected to the border (protect interior darks/greens)
lab, n = ndimage.label(bgmask)
border = set(np.unique(np.concatenate([lab[0],lab[-1],lab[:,0],lab[:,-1]]))) - {0}
conn = np.isin(lab, list(border))
if mode == 'alpha':
    conn = np.ones_like(bgmask)  # trust the source alpha everywhere
# grow by 2px so the soft edge band counts as connected
conn = ndimage.binary_dilation(conn, iterations=2)
if mode == 'green':
    conn = conn | ndimage.binary_dilation(bgmask, iterations=2)  # no green in the art: key enclosed pockets too
alpha = np.where(conn, a, 1.0)
# drop tiny floating specks
solid = alpha > 0.5
lab2, n2 = ndimage.label(solid)
if n2 > 1:
    sizes = ndimage.sum(solid, lab2, range(1, n2+1))
    keep = np.isin(lab2, [i+1 for i,s in enumerate(sizes) if s >= 40])
    alpha = np.where(solid & ~keep, 0, alpha)
out = im.copy()
if mode == 'green':
    m = np.maximum(r, b)
    out[...,1] = np.where(conn, np.minimum(g, m), g)   # despill edges
rgba = np.dstack([out, alpha*255]).clip(0,255).astype(np.uint8)
rgba[alpha==0, :3] = 0
Image.fromarray(rgba, 'RGBA').save(dst)
print(dst, 'opaque %.1f%%' % (100*(alpha>0.5).mean()), '')
