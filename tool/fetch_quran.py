"""Downloads the Quran text, Urdu + English translations, surah info and fonts
from quran.com / Google Fonts at build time (runs in CI) into assets/."""
import json
import os
import re
import sys
import time
import urllib.request

API = 'https://api.quran.com/api/v4'
OUT = 'assets/quran'
FONTS = 'assets/fonts'
os.makedirs(OUT, exist_ok=True)
os.makedirs(FONTS, exist_ok=True)


def get(url, binary=False, tries=5):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'all-in-one-build/1.0', 'Accept': 'application/json'})
            with urllib.request.urlopen(req, timeout=60) as r:
                data = r.read()
                return data if binary else json.loads(data)
        except Exception as e:
            print('retry', url, e)
            time.sleep(2 + i * 2)
    raise SystemExit('FAILED ' + url)


def clean(t):
    t = re.sub(r'<sup[^>]*>.*?</sup>', '', t or '')
    t = re.sub(r'<[^>]+>', '', t)
    return re.sub(r'\s+', ' ', t).strip()


# ---- pick translations ----
tr = get(API + '/resources/translations')['translations']
def pick(lang, prefer):
    cands = [t for t in tr if (t.get('language_name') or '').lower() == lang]
    for p in prefer:
        for t in cands:
            if p.lower() in ((t.get('author_name') or '') + ' ' + (t.get('name') or '')).lower():
                return t
    return cands[0]
en = pick('english', ['Saheeh International', 'Sahih International', 'Clear Quran'])
ur = pick('urdu', ['Jalandhry', 'Jalandhari', 'Junagarhi', 'Maududi'])
print('EN', en['id'], en.get('name'), en.get('author_name'))
print('UR', ur['id'], ur.get('name'), ur.get('author_name'))

# ---- chapters ----
chs = get(API + '/chapters?language=en')['chapters']
chapters = [{
    'n': c['id'],
    'name': c['name_simple'],
    'ar': c['name_arabic'],
    'tr': c['translated_name']['name'],
    'place': c['revelation_place'],
    'order': c['revelation_order'],
    'count': c['verses_count'],
    'bism': c.get('bismillah_pre', True),
} for c in chs]
assert len(chapters) == 114

# ---- verses ----
verses = []
for c in chapters:
    page = 1
    while True:
        d = get(f"{API}/verses/by_chapter/{c['n']}?language=en&words=false&translations={en['id']},{ur['id']}"
                f"&fields=text_uthmani&per_page=50&page={page}")
        for v in d['verses']:
            tmap = {t['resource_id']: clean(t['text']) for t in v.get('translations', [])}
            verses.append([c['n'], v['verse_number'], v['juz_number'], v['page_number'], v['text_uthmani'],
                           tmap.get(en['id'], ''), tmap.get(ur['id'], ''), v.get('sajdah_number') is not None])
        if not d['pagination'].get('next_page'):
            break
        page += 1
    print('chapter', c['n'], 'ok')
assert len(verses) == 6236, len(verses)
missing = sum(1 for v in verses if not v[5] or not v[6])
print('verses', len(verses), 'missing translations', missing)

json.dump({'en': {'id': en['id'], 'name': en.get('author_name') or en.get('name')},
           'ur': {'id': ur['id'], 'name': ur.get('author_name') or ur.get('name')},
           'chapters': chapters, 'verses': verses},
          open(f'{OUT}/quran.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))

# ---- surah info (context of revelation, themes) ----
info = {}
for c in chapters:
    d = get(f"{API}/chapters/{c['n']}/info?language=en")['chapter_info']
    info[str(c['n'])] = {'short': clean(d.get('short_text', '')), 'html': d.get('text', ''), 'source': d.get('source', '')}
json.dump(info, open(f'{OUT}/info.json', 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print('info ok')

# ---- fonts ----
fonts = {
    'AmiriQuran.ttf': ['https://github.com/google/fonts/raw/main/ofl/amiriquran/AmiriQuran-Regular.ttf'],
    'NotoNastaliqUrdu.ttf': ['https://github.com/google/fonts/raw/main/ofl/notonastaliqurdu/NotoNastaliqUrdu%5Bwght%5D.ttf'],
    'Literata.ttf': ['https://github.com/google/fonts/raw/main/ofl/literata/Literata%5Bopsz%2Cwght%5D.ttf'],
}
for name, urls in fonts.items():
    for u in urls:
        try:
            b = get(u, binary=True, tries=3)
            if len(b) > 50000:
                open(f'{FONTS}/{name}', 'wb').write(b)
                print('font', name, len(b))
                break
        except SystemExit as e:
            print(e)
    else:
        sys.exit('font download failed: ' + name)
print('done')
