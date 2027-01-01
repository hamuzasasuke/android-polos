"""Menggambar ikon Android Polos: python3 ikon.py <nomor generasi>. Membutuhkan Pillow."""
import math
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

N = sys.argv[1] if len(sys.argv) > 1 else '17'
S = 2048


def gradasi(a, b):
    k = Image.linear_gradient('L').resize((S, S))
    return Image.composite(Image.new('RGB', (S, S), b), Image.new('RGB', (S, S), a), k).convert('RGBA')


def bentuk(f):
    m = Image.new('L', (S, S), 0)
    f(ImageDraw.Draw(m))
    return m


def bergelombang(r, n, a, cx=S / 2, cy=S / 2):
    return [(cx + (r + a * math.cos(n * t)) * math.cos(t), cy + (r + a * math.cos(n * t)) * math.sin(t))
            for t in (i * math.tau / 1440 for i in range(1440))]


def bayangan(im, m, dy, blur, alfa):
    s = ImageChops.offset(m, 0, dy).filter(ImageFilter.GaussianBlur(blur)).point(lambda v: int(v * alfa))
    im.alpha_composite(Image.composite(Image.new('RGBA', (S, S), (20, 30, 20, 255)), Image.new('RGBA', (S, S), (0, 0, 0, 0)), s))


im = Image.new('RGBA', (S, S), (0, 0, 0, 0))
ubin = bentuk(lambda d: d.rounded_rectangle((200, 200, S - 200, S - 200), 370, fill=255))
bayangan(im, ubin, 24, 30, 0.35)
im.paste(gradasi('#9BE7B4', '#1F8F63'), (0, 0), ubin)

# roti: tepi bergelombang ala Material 3 Expressive
roti = bentuk(lambda d: d.polygon(bergelombang(560, 9, 42), fill=255))
bayangan(im, roti, 34, 36, 0.38)
im.paste(gradasi('#FFD9A0', '#F0A85B'), (0, 0), roti)

# gulungan kayu manis
g = ImageDraw.Draw(im)
for t in range(0, 2600):
    u = t / 2600
    sudut = -math.pi * 0.35 + u * math.tau * 1.55
    r = 300 + 195 * u
    lebar = 30 + 6 * math.sin(u * math.pi)
    x, y = S / 2 + r * math.cos(sudut), S / 2 + r * math.sin(sudut)
    g.ellipse((x - lebar, y - lebar, x + lebar, y + lebar), fill='#A4551F')

# nomor generasi di tengah
tengah = bentuk(lambda d: d.ellipse((S / 2 - 262, S / 2 - 262, S / 2 + 262, S / 2 + 262), fill=255))
bayangan(im, tengah, 10, 14, 0.25)
im.paste(Image.new('RGBA', (S, S), '#FFF8EC'), (0, 0), tengah)
h = ImageFont.truetype('/usr/share/fonts/opentype/inter/InterDisplay-ExtraBold.otf', 330)
k = g.textbbox((0, 0), N, font=h)
g.text((S / 2 - (k[0] + k[2]) / 2, S / 2 - (k[1] + k[3]) / 2), N, font=h, fill='#1C5B41')

im.resize((1024, 1024), Image.LANCZOS).save('ikon.icns')
im.resize((1024, 1024), Image.LANCZOS).save('/tmp/ikon.png')
