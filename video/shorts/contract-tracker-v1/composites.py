# Contract Tracker Short (2026-12-09, family P): tight composites of the 1440x1050 build screenshots so text is readable on a phone.
from PIL import Image
def comp(src, parts, size, out):
    im = Image.open(src).convert('RGB'); bg = im.getpixel((10, 950))
    c = Image.new('RGB', size, bg)
    for box, pos in parts:
        x, y, w, h = box; c.paste(im.crop((x, y, x+w, y+h)), pos)
    c.save(out); print(out, size)
# dash: Notice deadlines card title, Acme and Zendesk rows (name + date)
comp('test-dashboard.webp', [((138,186,320,34),(8,6)), ((145,230,255,55),(8,50)), ((510,230,160,55),(270,50)), ((145,292,255,55),(8,112)), ((510,292,160,55),(270,112))], (440,175), 'dash.png')
# late: contract title, Late notice badge, Decision panel, key date line
comp('test-late-notice.webp', [((122,175,490,36),(8,6)), ((935,235,375,150),(8,52)), ((337,440,320,26),(8,210))], (505,245), 'late.png')
# renew: title, current term, key date, terms history, event log rolled_over line
comp('test-renewed.webp', [((122,125,345,36),(8,6)), ((140,330,410,26),(8,54)), ((140,388,410,26),(8,86)), ((935,850,375,95),(8,124)), ((160,745,350,24),(8,225))], (430,258), 'renew.png')
# verdict: Outbox title, subjects and logged status
comp('test-outbox.webp', [((122,125,100,36),(8,6)), ((672,222,392,112),(8,52)), ((1212,222,80,112),(404,52))], (492,172), 'verdict.png')
