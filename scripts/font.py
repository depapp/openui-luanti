"""Renders the ASCII glyph textures the mod combines into in-world text."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

font_path = sys.argv[1] if len(sys.argv) > 1 else "/usr/share/fonts/truetype/jetbrains-mono/JetBrainsMono-Bold.ttf"
out = Path(__file__).resolve().parent.parent / "game/mods/openui/textures"
W, H = 16, 32
font = ImageFont.truetype(font_path, 25)
for code in range(33, 127):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(img).text((W / 2, 25), chr(code), font=font, fill=(255, 255, 255, 255), anchor="ms")
    img.save(out / f"openui_g{code}.png", optimize=True)
Image.new("RGBA", (W, H), (0, 0, 0, 0)).save(out / "openui_g32.png")
print("wrote", len(list(out.glob("openui_g*.png"))), "glyphs")
