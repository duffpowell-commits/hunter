#!/usr/bin/env python3
"""Paints the buttons, sheets, thumb rings and floor-mark brush in assets/art/ui/ (Dec 29 2026).
Everything here is made by this script: no photos, no downloads. python3 tools/gen_paint_ui.py  then re-import.
Look: worn dark leather and oil paint, light from the top left, solid shadow, no outlines (Duff, Dec 21)."""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, zoom

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "art", "ui")
SS = 2                                     # painted twice as big, then shrunk


def hexc(s):
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)]) / 255.0


def noise(h, w, cell, seed):
    r = np.random.default_rng(seed)
    g = r.random((int(h / cell) + 4, int(w / cell) + 4))
    y, x = np.mgrid[0:h, 0:w] / float(cell)
    return map_coordinates(g, [y + 1, x + 1], order=3, mode="nearest")


def strokes(h, w, seed, angle=0.12, length=64, thick=9):
    """Brush marks: noise pulled along a slowly bending direction, light and dark bristles beside each other."""
    r = np.random.default_rng(seed)
    n = gaussian_filter(r.standard_normal((h, w)), (thick * 0.42, 1))
    bend = (noise(h, w, 90, seed + 1) - 0.5) * 0.9 + angle
    y, x = np.mgrid[0:h, 0:w].astype(float)
    acc = np.zeros((h, w))
    for t in np.linspace(-length, length, 25):
        acc += map_coordinates(n, [y + np.sin(bend) * t, x + np.cos(bend) * t], order=1, mode="reflect")
    acc -= acc.mean()
    return acc / (acc.std() + 1e-6)


def slab(h, w, r, pad, seed, rough=2.2):
    """Signed distance to a rounded box whose edge a hand painted: negative inside."""
    y, x = np.mgrid[0:h, 0:w].astype(float)
    qx = np.abs(x - (w - 1) / 2) - ((w - 1) / 2 - pad - r)
    qy = np.abs(y - (h - 1) / 2) - ((h - 1) / 2 - pad - r)
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
    return d + (noise(h, w, 24, seed + 5) - 0.5) * rough * SS + (noise(h, w, 8, seed + 6) - 0.5) * rough * 0.5 * SS


def save(name, rgb, a):
    im = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])
    # premultiplied shrink, so the dark edge doesn't pick up the paint outside it
    p = im.copy()
    p[..., :3] *= p[..., 3:]
    h, w = p.shape[0] // SS, p.shape[1] // SS
    p = p[:h * SS, :w * SS].reshape(h, SS, w, SS, 4).mean((1, 3))
    p[..., :3] /= np.maximum(p[..., 3:], 1e-4)
    Image.fromarray((np.clip(p, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))
    print("PAINTED", name, w, h)


def plate(name, w, h, r, base, rim, seed, grain=0.10, light=0.30, sheen=0.16, alpha=1.0, pad=7, shadow=0.75):
    H, W = h * SS, w * SS
    d = slab(H, W, r * SS, pad * SS, seed)
    body = np.clip(0.5 - d / 2.0, 0, 1)
    b = strokes(H, W, seed)
    y, x = np.mgrid[0:H, 0:W].astype(float)
    # the paint: long strokes, a warmer patch here and there, lighter at the top where the lamp is
    v = 1.0 + grain * b + 0.10 * (noise(H, W, 60, seed + 9) - 0.5) + sheen * (0.5 - y / H)
    c = hexc(base)[None, None] * v[..., None]
    c = c * (1 + 0.10 * (noise(H, W, 75, seed + 3) - 0.5)[..., None] * np.array([1.0, 0.2, -0.6]))
    # a lip of light along the top left, a solid shadow under the bottom right: paint, not a line
    gy, gx = np.gradient(gaussian_filter(d, 2.0 * SS))
    lit = np.clip(-(gx * 0.55 + gy * 0.85), -1, 1)
    near = np.exp(-(np.clip(-d, 0, None) / (3.4 * SS)) ** 2)
    broken = np.clip(0.55 + 0.35 * b + 0.8 * (noise(H, W, 22, seed + 12) - 0.5), 0, 1)
    c = c + (hexc(rim) - c) * (np.clip(lit, 0, 1) * near * broken * light * 2.2)[..., None]
    c = c * (1 - 0.62 * np.clip(-lit, 0, 1) * np.exp(-(np.clip(-d, 0, None) / (6.0 * SS)) ** 2))[..., None]
    sh = gaussian_filter(np.roll(body, (2 * SS, 1 * SS), (0, 1)), 2.6 * SS) * shadow
    a = body * alpha + (1 - body * alpha) * sh * alpha
    c = np.where(body[..., None] > 0, c * body[..., None], 0) / np.maximum(body, 1e-4)[..., None] * (body * alpha / np.maximum(a, 1e-4))[..., None]
    save(name, c, a)


def ring(name, size, radius, width, seed, fill=0.0, gap=0.16):
    """A circle put down with one loaded brush: white, so the game tints it."""
    S = size * SS
    y, x = np.mgrid[0:S, 0:S].astype(float) - (S - 1) / 2
    rad, ang = np.hypot(x, y), np.arctan2(y, x)
    u = (ang / (2 * np.pi)) % 1.0
    # bristles run round the ring: noise in (angle, distance from its middle)
    g = np.random.default_rng(seed).random((26, 12))
    g = np.concatenate([g, g[:3]], 0)
    off = (rad - radius * SS) / (width * SS)
    br = map_coordinates(g, [u * 26, (off + 1) * 5.0 + 0.5], order=3, mode="nearest")
    wob = map_coordinates(np.concatenate([np.random.default_rng(seed + 1).random(18)] * 2), [u * 18], order=3, mode="wrap") - 0.5
    w = 0.62 + 0.38 * np.sin(np.pi * np.clip(u * 1.06, 0, 1)) ** 0.5
    a = np.clip((w * (1 + 0.35 * wob) - np.abs(off)) * 5.0, 0, 1)
    dry = np.clip((u - (1 - gap)) / gap, 0, 1)               # the brush runs dry before it meets itself
    a *= np.clip(1.25 - (0.45 + 0.9 * dry) * (br > 0.55 - 0.18 * dry) * br, 0, 1)
    if fill > 0:
        inside = np.clip((radius * SS - rad) / 3.0, 0, 1)
        a = np.maximum(a, inside * fill * (0.75 + 0.5 * noise(S, S, 26, seed + 4)))
    save(name, np.ones((S, S, 3)), a)


def knob(name, size, radius, base, rim, seed):
    S = size * SS
    y, x = np.mgrid[0:S, 0:S].astype(float) - (S - 1) / 2
    rad = np.hypot(x, y) + (noise(S, S, 12, seed) - 0.5) * 3 * SS
    d = rad - radius * SS
    body = np.clip(0.5 - d / 2, 0, 1)
    b = strokes(S, S, seed + 2, angle=-0.6, length=26)
    ball = np.clip(-(x * 0.55 + y * 0.83) / (radius * SS), -1, 1)
    c = hexc(base)[None, None] * (1 + 0.10 * b + 0.42 * ball)[..., None]
    c += (hexc(rim) - c) * (np.clip(ball - 0.35, 0, 1) * 0.8 * np.clip(0.6 + 0.3 * b, 0, 1))[..., None]
    sh = gaussian_filter(np.roll(body, (3 * SS, 1 * SS), (0, 1)), 3 * SS) * 0.7
    a = body + (1 - body) * sh
    save(name, c * (body / np.maximum(a, 1e-4))[..., None], a)


def fist(name, size, seed):
    """Four knuckles over a palm and a thumb across: bone-coloured paint."""
    S = size * SS
    k = S / 96.0
    y, x = np.mgrid[0:S, 0:S].astype(float) / k
    wob = (noise(S, S, 9, seed) - 0.5) * 1.6

    def box(cx, cy, hx, hy, r, a=0.0):
        dx, dy = x - cx, y - cy
        px, py = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
        qx, qy = np.abs(px) - hx + r, np.abs(py) - hy + r
        return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r + wob

    parts = [(box(52, 56, 27, 21, 9), 0.80)]
    for i, (cx, top) in enumerate([(31, 30), (44.5, 26), (58, 27), (71, 31)]):
        parts.append((box(cx, top + 14, 6.6, 15, 6), 1.0 - 0.05 * i))
    parts.append((box(45, 62, 21, 7.5, 7, -0.16), 1.08))
    b = strokes(S, S, seed + 3, angle=1.2, length=16)
    col = np.zeros((S, S, 3))
    a = np.zeros((S, S))
    for d, lum in parts:
        m = np.clip(0.5 - d * k / 1.5, 0, 1)
        gy, gx = np.gradient(gaussian_filter(d, 2.2 * SS) * k)
        lit = -(gx * 0.55 + gy * 0.85)
        near = np.exp(-(np.clip(-d, 0, None) / 4.0) ** 2)
        c = hexc("d9c9ae")[None, None] * (lum * (0.80 + 0.07 * b + 0.30 * lit * near - 0.45 * np.clip(-lit, 0, 1) * near))[..., None]
        c = c * (1 + 0.0)
        col = col * (1 - m[..., None]) + c * m[..., None]
        a = np.maximum(a, m)
    save(name, col, a)


def bar(name, w, h, seed):
    """One flat stroke, bristles running along it: white, tinted by the game (HP bars)."""
    H, W = h * SS, w * SS
    y, x = np.mgrid[0:H, 0:W].astype(float)
    g = np.random.default_rng(seed).random((9, 7))
    br = map_coordinates(g, [y / H * 7 + 0.5, x / W * 5 + 0.5], order=3, mode="nearest")
    edge = np.minimum(y, H - 1 - y) / H - 0.05 - 0.10 * noise(H, W, 10, seed + 1)
    ends = np.minimum(x, W - 1 - x) / H - 0.10 - 0.35 * br
    a = np.clip(np.minimum(edge * 14, ends * 5), 0, 1)
    v = 0.80 + 0.28 * br + 0.10 * (0.5 - y / H)
    save(name, np.dstack([v] * 3), a)


def flame(name, w, h, seed):
    """A candle flame: hot at the heart, licking to one side. Greys, so the game tints it."""
    H, W = h * SS, w * SS
    y, x = np.mgrid[0:H, 0:W].astype(float)
    t = 1 - y / (H - 1)                                      # 0 at the wick, 1 at the tip
    lean = 0.10 * W * np.sin(t * 2.4) * t
    half = 0.36 * W * np.clip(np.sin(np.pi * np.clip(t * 0.86 + 0.13, 0, 1)), 0, 1) ** 0.9 * (1 - 0.72 * t ** 1.4)
    d = np.abs(x - W / 2 - lean) - half + (noise(H, W, 16, seed) - 0.5) * 5 * SS
    a = np.clip(0.5 - d / (2.2 * SS), 0, 1) * np.clip((t - 0.03) * 24, 0, 1)
    b = strokes(H, W, seed + 1, angle=1.45, length=20)
    heart = np.exp(-(np.hypot((x - W / 2 - lean) / (0.30 * W), (y - 0.70 * H) / (0.30 * H))) ** 2)
    v = np.clip(0.62 + 0.42 * heart + 0.05 * b, 0, 1)
    save(name, np.dstack([v, v ** 1.15, v ** 1.35]), a)


def arrow(name, size, seed):
    """Two strokes that meet: this way down."""
    S = size * SS
    y, x = np.mgrid[0:S, 0:S].astype(float) / S
    b = strokes(S, S, seed, angle=0.8, length=24)
    wob = (noise(S, S, 22, seed + 2) - 0.5) * 0.05
    a = np.zeros((S, S))
    for x0 in (0.14, 0.86):
        p, q = np.array([x0, 0.24]), np.array([0.5 + (0.5 - x0) * 0.10, 0.80])
        u = np.clip(((x - p[0]) * (q - p)[0] + (y - p[1]) * (q - p)[1]) / ((q - p) @ (q - p)), 0, 1)
        d = np.hypot(x - p[0] - u * (q - p)[0], y - p[1] - u * (q - p)[1])
        a = np.maximum(a, np.clip((0.115 - 0.035 * u + wob - d) * S / (2.0 * SS), 0, 1))
    save(name, np.dstack([0.86 + 0.09 * b] * 3), a)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    plate("button", 224, 96, 13, "3b2f29", "c79a66", 11)
    plate("button_down", 224, 96, 13, "6a4526", "f0b667", 11, light=0.5)
    plate("button_off", 224, 96, 13, "241e1c", "5d5048", 11, light=0.16, grain=0.07)
    # The thumbs' buttons in a fight are round, so the gaps between them stay even all the way round STRIKE (Dec 31 2026).
    plate("disc", 160, 160, 73, "41342d", "c79a66", 12, light=0.5)
    plate("disc_down", 160, 160, 73, "6a4526", "f0b667", 12, light=0.5)
    plate("disc_off", 160, 160, 73, "2b2320", "9a7a58", 12, light=0.36, grain=0.08)
    plate("sheet", 320, 320, 20, "1d1714", "8f6d49", 31, grain=0.09, light=0.26, sheen=0.22)
    plate("strip", 224, 80, 9, "120e0c", "6d543a", 47, grain=0.10, light=0.16, alpha=0.90, pad=4, shadow=0.5)
    plate("track", 96, 24, 7, "0d0a09", "4f4030", 53, light=0.10, pad=2, shadow=0.3)
    ring("ring", 256, 112, 7, 61)
    ring("mark", 512, 236, 13, 67, fill=0.42, gap=0.08)       # on the floor: its outside edge is the true radius
    ring("loop", 256, 114, 10, 89, gap=0.22)                   # on the floor: stand here
    knob("knob", 96, 38, "c07a2c", "ffd9a0", 71)
    knob("grab", 44, 18, "c07a2c", "ffd9a0", 71)
    knob("knob_dim", 96, 38, "57493f", "b79d80", 73)
    fist("fist", 96, 79)
    bar("stroke", 256, 32, 83)
    flame("flame", 64, 112, 97)
    arrow("arrow", 128, 101)
