# Builds tighter composite stills from the 1440x1050 screenshots so text is readable on a phone.
from PIL import Image
def comp(src, parts, size, out):
    im = Image.open(src).convert('RGB'); bg = im.getpixel((10, 600))
    c = Image.new('RGB', size, bg)
    for box, pos in parts:
        x, y, w, h = box; c.paste(im.crop((x, y, x+w, y+h)), pos)
    c.save(out); print(out, size)
# today: title, the card's text, Overdue badge and Start button
comp('test-today.webp', [((270,62,200,42),(10,8)), ((280,222,310,78),(10,60)), ((995,240,165,48),(150,146))], (330,205), 'today.png')
# fix: card text + badge (missed at 21:00)
comp('test-today.webp', [((280,222,310,78),(8,8)), ((995,240,165,48),(150,92))], (326,148), 'fix.png')
# verdict: site, daily, monthly score and open actions columns
comp('test-sites.webp', [((280,175,130,255),(0,0)), ((510,175,135,255),(130,0)), ((705,175,160,255),(265,0)), ((882,175,95,255),(425,0))], (520,255), 'verdict.png')
