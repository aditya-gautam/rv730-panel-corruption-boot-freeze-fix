#!/usr/bin/env python3
# Usage: rectify_photos.py <photo> <out.jpg> <scale> <x,y TL> <x,y TR> <x,y BR> <x,y BL> ["x0,y0,x1,y1;..." blur boxes as fractions]
# Rough corners are given at preview scale (multiplied by <scale>); the original photos are not in the repository.
# Perspective-rectify screen photos: refine rough corners on the bright screen area, warp to 16:9, blur
# regions holding on-screen text, strip all metadata (EXIF incl. location) by re-encoding.
import sys, numpy as np
from PIL import Image, ImageFilter
def coeffs(dst, src):
    A, b = [], []
    for (x, y), (u, v) in zip(dst, src):
        A += [[x, y, 1, 0, 0, 0, -u*x, -u*y], [0, 0, 0, x, y, 1, -v*x, -v*y]]; b += [u, v]
    return np.linalg.solve(np.array(A, float), np.array(b, float)).tolist()
def refine(img, rough, win):
    g = np.asarray(img.convert("L"), float)
    out = []
    for (cx, cy), (sx, sy) in zip(rough, [(-1,-1),(1,-1),(1,1),(-1,1)]):
        x0, x1, y0, y1 = int(cx-win), int(cx+win), int(cy-win), int(cy+win)
        sub = g[y0:y1, x0:x1]; thr = (sub.max() + sub.min()) / 2
        ys, xs = np.nonzero(sub > thr)
        score = sx*xs + sy*ys                       # extreme bright pixel toward the corner
        i = np.argmax(score); out.append((x0 + xs[i], y0 + ys[i]))
    return out
src, dst, scale = sys.argv[1], sys.argv[2], float(sys.argv[3])
rough = [tuple(float(v)*scale for v in p.split(",")) for p in sys.argv[4:8]]
blur = sys.argv[8] if len(sys.argv) > 8 else ""
img = Image.open(src).convert("RGB")
c = refine(img, rough, 14*scale)
W, H = 1366, 768
out = img.transform((W, H), Image.PERSPECTIVE, coeffs([(0,0),(W,0),(W,H),(0,H)], c), Image.BICUBIC)
for box in filter(None, blur.split(";")):
    x0, y0, x1, y1 = [int(float(v)*W) if i % 2 == 0 else int(float(v)*H) for i, v in enumerate(box.split(","))]
    out.paste(out.crop((x0, y0, x1, y1)).filter(ImageFilter.GaussianBlur(14)), (x0, y0))
out.save(dst, "JPEG", quality=88)                    # no exif passed -> metadata stripped
print(dst, "corners", [(round(x), round(y)) for x, y in c])
