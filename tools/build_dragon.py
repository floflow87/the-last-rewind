"""Dragon d'or de Maître Bu : la planche d'origine (assets/fx/wu_dragon.png) ne montre que la tête et un bout de cou.
On en tire une tête détachée et un corps complet déroulé à plat (écailles, crête, ventre, queue en flamme) ;
scripts/fx.gd ("wyrm") courbe ce ruban le long du trajet de la tête. Adoucit aussi les bords de wu_palms."""
import json, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
FX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "fx")
sheet = Image.open(os.path.join(FX, "wu_dragon.png")).convert("RGB")
def frame(i): return np.asarray(sheet.crop((i % 8 * 527, i // 8 * 300, i % 8 * 527 + 527, i // 8 * 300 + 300))).astype(np.float32)
def sample(im, x, y):
    x = np.clip(x, 0, im.shape[1] - 1.01); y = np.clip(y, 0, im.shape[0] - 1.01)
    i, j = x.astype(int), y.astype(int); u, v = (x - i)[..., None], (y - j)[..., None]
    return (im[j, i] * (1 - u) + im[j, i + 1] * u) * (1 - v) + (im[j + 1, i] * (1 - u) + im[j + 1, i + 1] * u) * v

# ------------------------------------------------ un motif de corps mis à plat : deux dents de crête
f = frame(25)
ridge = np.polyfit([160, 180, 200, 220, 240, 260, 280], [132, 126, 123.5, 123, 124.5, 127.2, 131], 4)
belly = np.polyfit([180, 190, 200, 210, 220, 240, 260, 280], [175.5, 173, 171.8, 171.4, 171.8, 175, 180, 186], 4)
N, HT, V0, V1 = 164, 192, -0.72, 1.06                   # motif : N colonnes ; v = 0 sur l'échine, 1 sous le ventre
u = np.linspace(0, 1, N + 24)[None, :]; v = np.linspace(V0, V1, HT)[:, None]
xr, xb = 187 + (267 - 187) * (N + 24) / N * u * 0.93, 190 + (258 - 190) * (N + 24) / N * u * 0.93
yr, yb = np.polyval(ridge, xr), np.polyval(belly, xb)
lean = np.where(v < 0, 1.0, 1.0)
t = sample(f, xr + (xb - xr) * v * lean, yr + (yb - yr) * v)
w = np.linspace(0, 1, 24)[None, :, None]                  # raccord fondu du motif
tile = t[:, :N].copy(); tile[:, :24] = t[:, :24] * w + t[:, N:N + 24] * (1 - w)
tile *= (np.clip((v - V0) / 0.06, 0, 1) * np.clip((V1 - v) / 0.04, 0, 1))[..., None]
halo = np.clip((tile[..., 1] - 28) / 45, 0, 1); tile *= np.where(v < -0.02, halo, 1)[..., None]      # sans la lueur rouge du fond
m = tile.mean((0, 2)); tile *= (m.mean() / m)[None, :, None] ** 0.5

# ------------------------------------------------ corps entier : cou -> queue, il s'affine et finit en flamme
L, H = 1500, 200                                          # u = 0 au cou
body = np.zeros((H, L, 3), np.float32); x = np.arange(L) / L
k = np.interp(x, [0, .12, .35, .6, .8, .93, 1], [.80, .90, 1.0, .84, .56, .27, .13])      # épaisseur locale
s = np.cumsum(1 / k) * 0.92                               # les écailles rapetissent avec lui
yy = np.arange(H)[:, None]; mid = HT * (0.5 - V0) / (V1 - V0)
rows = (yy - H * 0.56) / k[None, :] / 0.86 + mid
cols = np.broadcast_to((-s % N)[None, :], rows.shape)     # crête couchée vers la queue
big = np.concatenate([tile, tile[:, :2]], 1); ok = (rows > 0) & (rows < HT - 1)
body = sample(big, cols, rows) * ok[..., None]
S = 3; tuft = Image.new("RGB", (460 * S, H * S)); d = ImageDraw.Draw(tuft); rng = np.random.default_rng(4)
for a, ln, th in sorted([(-.36, 235, 13), (.32, 220, 13), (-.2, 300, 15), (.16, 290, 15), (-.04, 370, 17), (-.5, 150, 9), (.46, 140, 9)], key=lambda q: -abs(q[0])):
    for z, c in ((1.0, (225, 105, 10)), (.72, (250, 170, 40)), (.36, (255, 232, 140))):
        top, bot = [], []
        for q in np.linspace(0, 1, 40):
            px = 10 + ln * q * (0.6 + 0.4 * z); py = H * .56 + np.sin(q * 2.2) * a * 150 + 9 * np.sin(q * 5 + a * 9) * q
            ww = th * z * np.sin(np.pi * min(1, q * .8 + .2)) ** .8 * (1 - q) ** .45
            top.append((px * S, (py - ww) * S)); bot.append((px * S, (py + ww) * S))
        d.polygon(top + bot[::-1], fill=c)
tuft = np.asarray(tuft.resize((460, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(.7))).astype(np.float32)
full = np.zeros((H, L + 380, 3), np.float32); full[:, :L] = body
full[:, L - 80:L + 380] = np.maximum(full[:, L - 80:L + 380], tuft)
Image.fromarray(np.clip(full, 0, 255).astype(np.uint8)).save(os.path.join(FX, "wu_wyrm_body.png"), optimize=True)

# ------------------------------------------------ tête : cou fondu vers l'arrière (le ruban prend le relais dessous)
h = frame(17)[60:262, 128:445].copy(); X = np.arange(h.shape[1])[None, :]; Y = np.arange(h.shape[0])[:, None]
fade = np.clip((X - 14 - 26 * np.clip((Y - 90) / 60, 0, 1)) / 46, 0, 1); horns = Y < 66           # les bois, en haut, restent entiers
h *= np.where(horns, 1, fade ** 1.3)[..., None]
Image.fromarray(np.clip(h, 0, 255).astype(np.uint8)).save(os.path.join(FX, "wu_wyrm_head.png"), optimize=True)
json.dump({"head": [h.shape[1], h.shape[0]], "neck": [62, 129], "body": [L + 380, H], "axis": 0.56, "neck_px": 0.86},
          open(os.path.join(FX, "wu_wyrm.json"), "w"))

# ------------------------------------------------ rafale de poings : elle s'ouvre en cône depuis la main au lieu d'être coupée droit
src = os.path.join(FX, "wu_palms.png"); p = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
W, HH = 356, 200; X = (np.arange(W) / W)[None, :]; Y = np.abs((np.arange(HH) - 100) / 100)[:, None]
open_ = 0.16 + 0.9 * np.clip(X / 0.42, 0, 1) ** 0.7
mask = np.clip((open_ - Y) / 0.22, 0, 1) * np.clip((1 - X) / 0.12, 0, 1) * np.clip((1.0 - Y) / 0.1, 0, 1)
out = p.copy()
for i in range(43):
    a, b = i % 8 * W, i // 8 * HH; out[b:b + HH, a:a + W] *= mask[..., None]
if not json.load(open(os.path.join(FX, "wu_palms.json"))).get("cone"):
    Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).save(src, optimize=True)
    j = json.load(open(os.path.join(FX, "wu_palms.json"))); j["cone"] = True; json.dump(j, open(os.path.join(FX, "wu_palms.json"), "w"))
