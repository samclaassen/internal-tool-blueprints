# NPS Surveys Short (2026-12-11, family G): tight composites of the 1440x1050 build screenshots so text is readable on a phone.
from PIL import Image
def comp(src, parts, size, out):
    im = Image.open(src).convert('RGB'); bg = im.getpixel((10, 1040))
    c = Image.new('RGB', size, bg)
    for box, pos in parts:
        x, y, w, h = box; c.paste(im.crop((x, y, x+w, y+h)), pos)
    c.save(out); print(out, size)
# dash: the This month card (NPS 25 from 12 responses)
comp('test-dashboard.webp', [((24,170,390,232),(6,6))], (402,244), 'dash.png')
# send: Daily send title, Run job now, 167 due / next send goes to 100, first rows
comp('test-send-preview.webp', [((22,118,160,40),(8,6)), ((22,226,116,40),(8,52)), ((22,282,436,32),(8,102)), ((24,318,200,144),(8,140)), ((1036,318,120,144),(240,140))], (440,290), 'send.png')
