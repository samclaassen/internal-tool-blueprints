# Document Requests Short (2026-12-14, family D): tight composites of the 1440x1050 build screenshots, plus a verdict card.
from PIL import Image, ImageDraw, ImageFont
B = '../../psf/public/builds/document-requests/'
def comp(src, parts, size, out):
    im = Image.open(B + src).convert('RGB'); bg = im.getpixel((10, 1040))
    c = Image.new('RGB', size, bg)
    for box, pos in parts:
        x, y, w, h = box; c.paste(im.crop((x, y, x+w, y+h)), pos)
    c.save(out); print(out, size)
# reqs: Requests title, Number/Client column and Client progress column for the four requests
comp('test-requests.webp', [((20,115,130,38),(8,6)), ((24,190,226,172),(8,50)), ((812,190,182,172),(244,50))], (434,230), 'reqs.png')
# page: R-0012 header with the three progress cards, then the bank statements item with Accept / Request changes
comp('test-request-page.webp', [((20,115,450,36),(4,4)), ((20,196,475,80),(4,48)), ((36,470,390,48),(4,136)), ((60,526,280,26),(4,188)), ((36,588,86,38),(4,224)), ((444,588,152,38),(98,224))], (484,268), 'page.png')
# client: client view heading with 5 of 7 done, then the bank statements item with Delete / Upload
comp('test-client-view.webp', [((20,75,300,110),(4,4)), ((36,200,190,28),(4,118)), ((36,262,410,152),(4,156))], (418,312), 'client.png')
# verdict card
W, H = 1120, 600
c = Image.new('RGB', (W, H), (244, 241, 234)); d = ImageDraw.Draw(c)
F = '/home/daytona/.fonts/'
import glob; fonts = sorted(glob.glob(F + '*.ttf')); print(fonts)
def font(name, size):
    m = [f for f in fonts if name in f]; return ImageFont.truetype(m[0] if m else fonts[0], size)
big = font('Sans-500', 76); mid = font('Sans-500', 50); small = font('Sans-400', 44)
d.text((60, 50), '14/14 checks passed', font=big, fill=(47, 125, 79))
d.text((60, 150), '23 automated tests', font=mid, fill=(26, 26, 23))
d.text((60, 220), '33 spec gaps found, all fixed', font=mid, fill=(26, 26, 23))
d.line([(60, 315), (1060, 315)], fill=(26, 26, 23), width=3)
d.text((60, 345), 'NOT TESTED', font=mid, fill=(240, 80, 15))
d.text((60, 420), 'Real email delivery', font=small, fill=(77, 74, 67))
d.text((60, 485), 'A real scheduler', font=small, fill=(77, 74, 67))
c.save('verdict.png'); print('verdict.png')
