# makes the service logos and language flags the phone page carries inside app.js (the page may load nothing from outside).
# usage: build.py <folder with raw/ si/ flags/> <app.js>
import base64, io, re, sys, pathlib
from urllib.parse import quote
from PIL import Image, ImageChops
D = pathlib.Path(sys.argv[1]); js = pathlib.Path(sys.argv[2])
S = 96  # shown at up to 32 px on a 3x phone

def png(im):
    im = im.crop(im.getchannel('A').point(lambda a: 255 if a > 10 else 0).getbbox())
    side = max(im.size); sq = Image.new('RGBA', (side, side), (0, 0, 0, 0)); sq.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
    sq = sq.resize((S, S), Image.LANCZOS); b = io.BytesIO()
    sq.quantize(128, method=Image.Quantize.FASTOCTREE).save(b, 'PNG', optimize=True)
    return 'data:image/png;base64,' + base64.b64encode(b.getvalue()).decode()

def svg(s):
    s = re.sub(r'<\?xml.*?\?>|<!--.*?-->|<title>.*?</title>', '', s, flags=re.S); s = re.sub(r'\s+', ' ', s).replace('> <', '><').strip()
    return 'data:image/svg+xml,' + quote(s.replace('"', "'"), safe=" ='/:;,.()-+*@!$&?<>").replace('#', '%23').replace('<', '%3C').replace('>', '%3E')

def off_white(im):
    """white behind it goes: how far a pixel is from white is how solid it is, and the white is taken back out of its colour"""
    im = im.convert('RGB'); out = Image.new('RGBA', im.size); px = []
    for r, g, b in im.getdata():
        a = min(1, (255 - min(r, g, b)) / 120)
        px.append((0, 0, 0, 0) if a < .06 else tuple(max(0, min(255, round((c - 255 * (1 - a)) / a))) for c in (r, g, b)) + (round(a * 255),))
    out.putdata(px); return out

def light_only(im):
    """a white drawing on a dark tile: its brightness is its shape"""
    a = im.convert('L').point(lambda v: 0 if v < 60 else min(255, round((v - 60) * 1.5)))
    out = Image.new('RGBA', im.size, (255, 255, 255, 0)); out.putalpha(a); return out

def one(name, color, defs=''):
    s = (D / 'si' / f'{name}.svg').read_text(encoding='utf-8')
    return svg(s.replace(' role="img"', '').replace('<path ', f'{defs}<path fill="{color}" ', 1))

raw = lambda n: Image.open(D / 'raw' / n).convert('RGBA')
grad = lambda a, b, x='0', y='1': f'<linearGradient id="g" x1="0" y1="0" x2="{x}" y2="{y}"><stop stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'
rd = raw('rd-logo.png'); os_ = raw('os.png'); mf = raw('mediafusion.png')
def left_part(im):  # the mark before the name: up to the first empty column
    a = im.getchannel('A'); x = a.getbbox()[0]
    while x < im.width and a.crop((x, 0, x + 1, im.height)).getextrema()[1] > 10: x += 1
    return im.crop((0, 0, x, im.height))
def inside(im, part, shape):
    """the drawing in the middle of a round logo without the circle around it: shape says how solid a pixel of it is"""
    im = im.crop(im.getchannel('A').getbbox()); c = im.width / 2; r = c * part; out = Image.new('RGBA', im.size); p = im.load(); q = out.load()
    for y in range(im.height):
        for x in range(im.width):
            if (x + .5 - c) ** 2 + (y + .5 - im.height / 2) ** 2 < r * r: q[x, y] = shape(*p[x, y])
    return out
logos = {
    'realdebrid': png(left_part(rd)), 'opensubtitles': png(inside(left_part(os_), .95, lambda r, g, b, a: (255, 255, 255, 255 - a))),
    'torrentio': png(inside(raw('torrentio.png'), .85, lambda r, g, b, a: (31, 191, 95, max(0, min(255, round((g - 45) * 3)))))),
    'comet': png(light_only(raw('comet.png'))), 'mediafusion': png(off_white(mf.crop((0, 0, mf.width, int(mf.height * .7))))),
    'torrentsdb': svg((D / 'raw/torrentsdb.svg').read_text(encoding='utf-8')), 'torbox': svg((D / 'raw/torbox.svg').read_text(encoding='utf-8')),
    'stremio': one('stremio', 'url(#g)', grad('#8a5aff', '#2a66e8')), 'tmdb': one('themoviedatabase', 'url(#g)', grad('#90cea1', '#01b4e4', '1', '0')),
    'trakt': one('trakt', '#c078ee'), 'kitsu': one('kitsu', '#fd755c'), 'anilist': one('anilist', '#02a9ff'), 'imdb': one('imdb', '#f5c518'),
    'netflix': one('netflix', '#e50914'), 'max': one('hbomax', '#fff'), 'hbo': one('hbo', '#fff'), 'crunchyroll': one('crunchyroll', '#ff5e00'),
    'appletv': one('appletv', '#fff'), 'paramount': one('paramountplus', '#3b82ff'),
}
langs = 'en nl de fr es es-mx it pt pt-br pl ru uk tr ar he fa hi ja ko zh vi th id ms sv no nb da fi is cs sk hu ro bg el hr sr sl bs mk sq et lv lt ca eu gl bn ta te ml ur ka hy az kk mn tl sw af ku si km my ne ga cy eo lb be uz'.split()
flags = {}
for l in langs:
    s = (D / 'flags/package/flags/language' / f'{l}.svg').read_text(encoding='utf-8')
    s = re.sub(r'<mask.*?</mask>', '', s, flags=re.S); s = s.replace('<g mask="url(#a)">', '<g>').replace(' width="512" height="512"', '')
    flags[l] = svg(s)
block = '/*art: logos and flags, made by phone-app/art/build.py (do not edit)*/\nconst LOGOS = {\n' + ',\n'.join(f'  {k}: "{v}"' for k, v in logos.items()) + '\n}\nconst FLAGS = {\n' + ',\n'.join(f'  "{k}": "{v}"' for k, v in flags.items()) + '\n}\n/*end art*/'
t = js.read_text(encoding='utf-8')
t = re.sub(r'/\*art: .*?/\*end art\*/', lambda _: block, t, flags=re.S) if '/*end art*/' in t else t.replace("'use strict'\n", "'use strict'\n" + block + '\n', 1)
js.write_text(t, encoding='utf-8', newline='\n')
print(len(block), 'bytes;', {k: len(v) for k, v in logos.items()})
