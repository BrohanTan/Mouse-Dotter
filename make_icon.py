from PIL import Image, ImageDraw
import numpy as np, os, subprocess

size = 1024
# Diagonal green gradient.
x, y = np.meshgrid(np.linspace(0, 1, size), np.linspace(0, 1, size))
t = np.clip((x * 0.55 + y * 0.45), 0, 1)
start = np.array([52, 211, 121], dtype=float)
end = np.array([5, 107, 69], dtype=float)
rgb = (start[None, None, :] * (1 - t[..., None]) + end[None, None, :] * t[..., None]).astype('uint8')
img = Image.fromarray(rgb, 'RGB').convert('RGBA')
mask = Image.new('L', (size, size), 0)
ImageDraw.Draw(mask).rounded_rectangle((56, 56, size - 56, size - 56), radius=210, fill=255)
img.putalpha(mask)
draw = ImageDraw.Draw(img, 'RGBA')

# Soft green dot behind the cursor.
draw.ellipse((470, 300, 810, 640), fill=(24, 166, 90, 92))
draw.ellipse((558, 388, 722, 552), fill=(235, 255, 244, 220))

# White cursor arrow; outline gives contrast on the green field.
pts = [(395, 245), (395, 700), (510, 594), (590, 768), (676, 729), (594, 563), (750, 563)]
shadow = [(px + 16, py + 22) for px, py in pts]
draw.polygon(shadow, fill=(0, 55, 32, 120))
draw.polygon(pts, fill=(250, 255, 252, 255), outline=(10, 85, 52, 255), width=12)

# Two click arcs.
for w, bb, alpha in [(16, (640, 166, 860, 386), 235), (14, (712, 242, 900, 430), 170)]:
    draw.arc(bb, start=285, end=48, fill=(240, 255, 246, alpha), width=w)

iconset = '/Applications/MouseDotter/.build/AppIcon.iconset'
os.makedirs(iconset, exist_ok=True)
for base in (16, 32, 128, 256, 512):
    for scale, suffix in ((1, ''), (2, '@2x')):
        s = base * scale
        resized = img.resize((s, s), Image.Resampling.LANCZOS)
        resized.save(f'{iconset}/icon_{base}x{base}{suffix}.png')
subprocess.run(['iconutil', '-c', 'icns', iconset, '-o', '/Applications/MouseDotter/Resources/AppIcon.icns'], check=True)
print('wrote icon')
