#!/usr/bin/env python3
"""Generate the Muslim Plus prayer-time and tools site.

Every page is real: prayer times come from the Aladhan API for the city and the
current month (cached under data/cache), the Hijri date comes from the same
response, and the qibla bearing is computed from the city's coordinates. Nothing
is spun text: the tables are the data.

usage: python3 build.py [--limit N]
"""
import json
import math
import os
import sys
import time
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, 'docs')
CACHE = os.path.join(ROOT, 'data', 'cache')
SITE = 'https://wsalahe.github.io/Muslim-Plus'
APP = 'https://www.muslimplus.dpdns.org'
UA = {'User-Agent': 'curl/8.0'}
CLOCK_JS = open(os.path.join(ROOT, 'clock.js'), encoding='utf-8').read().strip()

MONTHS_AR = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو',
             'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر']
MONTHS_EN = ['January', 'February', 'March', 'April', 'May', 'June', 'July',
             'August', 'September', 'October', 'November', 'December']
PRAYERS_AR = [('Fajr', 'الفجر'), ('Sunrise', 'الشروق'), ('Dhuhr', 'الظهر'),
              ('Asr', 'العصر'), ('Maghrib', 'المغرب'), ('Isha', 'العشاء')]
PRAYERS_EN = [('Fajr', 'Fajr'), ('Sunrise', 'Sunrise'), ('Dhuhr', 'Dhuhr'),
              ('Asr', 'Asr'), ('Maghrib', 'Maghrib'), ('Isha', 'Isha')]

CITIES = json.load(open(os.path.join(ROOT, 'data', 'cities.json'), encoding='utf-8'))
import tools as toolmod  # noqa: E402

CSS = """
:root{--g:#0c5c5e;--gold:#d4af37;--ink:#14211f;--bg:#f7f6f1}
*{box-sizing:border-box}
body{margin:0;font-family:system-ui,-apple-system,"Segoe UI",Tahoma,sans-serif;background:var(--bg);color:var(--ink);line-height:1.7}
header{background:var(--g);color:#fff;padding:14px 18px}
header a{color:#fff;text-decoration:none;font-weight:700}
main{max-width:820px;margin:0 auto;padding:18px 16px 60px}
h1{font-size:1.6rem;margin:.4em 0}
h2{font-size:1.2rem;margin-top:1.6em}
table{width:100%;border-collapse:collapse;background:#fff;border-radius:10px;overflow:hidden;font-variant-numeric:tabular-nums}
th,td{padding:9px 10px;border-bottom:1px solid #eceae2;text-align:center}
th{background:#eef3f1;font-weight:600}
tr:last-child td{border-bottom:0}
.today{background:#fff8e1;font-weight:700}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:8px;padding:0;list-style:none}
.grid a{display:block;background:#fff;border:1px solid #e6e3d8;border-radius:10px;padding:10px 12px;text-decoration:none;color:var(--g);font-weight:600}
.note{color:#5b6b68;font-size:.92rem}
.card{background:#fff;border:1px solid #e6e3d8;border-radius:12px;padding:16px;margin:14px 0}
label{display:block;margin-top:10px;font-weight:600}
input,select{width:100%;padding:9px;border:1px solid #cfd8d5;border-radius:8px;font-size:1rem;margin-top:4px}
button{margin-top:14px;background:var(--g);color:#fff;border:0;border-radius:8px;padding:11px 18px;font-size:1rem;font-weight:700}
.out{margin-top:14px;font-size:1.05rem}
footer{max-width:820px;margin:0 auto;padding:0 16px 40px;color:#5b6b68;font-size:.9rem}
nav.langs a{margin-inline-end:12px;color:#fff;text-decoration:underline;font-weight:400}
"""


def fetch(url):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=40) as r:
        return json.loads(r.read().decode('utf-8'))


def month_data(city, year, month):
    os.makedirs(CACHE, exist_ok=True)
    key = f"{city['slug']}-{year}-{month:02d}.json"
    path = os.path.join(CACHE, key)
    if os.path.exists(path):
        return json.load(open(path, encoding='utf-8'))
    q = urllib.parse.urlencode({'city': city['en'], 'country': city['country_en'],
                                'method': city.get('method', 5)})
    try:
        data = fetch(f'https://api.aladhan.com/v1/calendarByCity/{year}/{month}?{q}')
    except Exception as e:  # noqa: BLE001
        print('skip', city['slug'], e)
        return None
    if not data.get('data'):
        print('skip', city['slug'], 'no data')
        return None
    json.dump(data, open(path, 'w', encoding='utf-8'), ensure_ascii=False)
    time.sleep(0.15)
    return data


def qibla(lat, lon):
    kaaba = (21.4225, 39.8262)
    p1, p2 = math.radians(lat), math.radians(kaaba[0])
    dl = math.radians(kaaba[1] - lon)
    y = math.sin(dl) * math.cos(p2)
    x = math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl)
    return (math.degrees(math.atan2(y, x)) + 360) % 360


def compass(bearing, lang):
    dirs_ar = ['شمال', 'شمال شرق', 'شرق', 'جنوب شرق', 'جنوب', 'جنوب غرب', 'غرب', 'شمال غرب']
    dirs_en = ['north', 'north-east', 'east', 'south-east', 'south', 'south-west', 'west', 'north-west']
    idx = int((bearing + 22.5) // 45) % 8
    return (dirs_ar if lang == 'ar' else dirs_en)[idx]


def page(lang, title, desc, body, canonical, alternates, extra_head=''):
    other = 'en' if lang == 'ar' else 'ar'
    dir_attr = 'rtl' if lang == 'ar' else 'ltr'
    alts = ''.join(f'<link rel="alternate" hreflang="{l}" href="{u}">' for l, u in alternates.items())
    nav_home = f'{SITE}/{lang}/'
    tools = f'{SITE}/{lang}/tools/'
    times = f'{SITE}/{lang}/prayer-times/'
    nav = ('<a href="%s">%s</a> · <a href="%s">%s</a> · <a href="%s">%s</a>' % (
        nav_home, 'الرئيسية' if lang == 'ar' else 'Home',
        times, 'مواقيت الصلاة' if lang == 'ar' else 'Prayer times',
        tools, 'الأدوات' if lang == 'ar' else 'Tools'))
    lang_switch = (f'<a href="{alternates.get(other, nav_home)}">'
                   f'{"English" if lang == "ar" else "العربية"}</a>')
    return f"""<!doctype html>
<html lang="{lang}" dir="{dir_attr}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>{title}</title>
<meta name="description" content="{desc}">
<link rel="canonical" href="{canonical}">
{alts}
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:url" content="{canonical}">
<meta property="og:type" content="website">
<style>{CSS}</style>
{extra_head}
</head>
<body>
<header><a href="{nav_home}">Muslim Plus</a><nav class="langs" style="margin-top:6px">{nav} · {lang_switch}</nav></header>
<main>
{body}
</main>
<footer>
<p>{'التطبيق مجاني بالكامل وخالٍ من الإعلانات: مواقيت الصلاة، المصحف، التلاوات والأذكار.' if lang == 'ar' else 'The app is completely free and ad-free: prayer times, the Quran, recitations and adhkar.'} <a href="{APP}/">{'تحميل التطبيق' if lang == 'ar' else 'Get the app'}</a></p>
<p>{'المواقيت محسوبة عبر Aladhan API' if lang == 'ar' else 'Times computed via the Aladhan API'} · <a href="{SITE}/sitemap.xml">sitemap</a></p>
</footer>
</body>
</html>
"""


def write(path, html):
    full = os.path.join(OUT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    open(full, 'w', encoding='utf-8').write(html)


def city_page(city, lang, data):
    days = data['data']
    tz = days[0]['meta']['timezone']
    try:
        today = datetime.now(ZoneInfo(tz)).date().isoformat()
    except Exception:  # noqa: BLE001
        today = datetime.now(timezone.utc).date().isoformat()
    hijri = days[0]['date']['hijri']
    now_row = None
    for d in days:
        g = d['date']['gregorian']['date']  # dd-mm-yyyy
        iso = '-'.join(reversed(g.split('-')))
        d['_iso'] = iso
        if iso == today:
            now_row = d
    if now_row is None:
        now_row = days[0]
    hij = now_row['date']['hijri']
    name = city['ar'] if lang == 'ar' else city['en']
    country = city['country_ar'] if lang == 'ar' else city['country_en']
    bearing = qibla(city['lat'], city['lon'])
    gm_num = now_row['date']['gregorian']['month']['number']
    month_name = MONTHS_AR[gm_num - 1] if lang == 'ar' else MONTHS_EN[gm_num - 1]
    year = now_row['date']['gregorian']['year']
    slug = city['slug']
    canonical = f'{SITE}/{lang}/prayer-times/{slug}/'
    alts = {'ar': f'{SITE}/ar/prayer-times/{slug}/', 'en': f'{SITE}/en/prayer-times/{slug}/',
            'x-default': f'{SITE}/ar/prayer-times/{slug}/'}
    pairs = PRAYERS_AR if lang == 'ar' else PRAYERS_EN

    def rows(day):
        cells = ''.join(
            f'<td data-k="{k}">{day["timings"][k].split(" ")[0]}</td>' for k, _ in pairs)
        return cells

    today_cells = ''.join(
        f'<tr><td>{label}</td><td data-k="{k}">{now_row["timings"][k].split(" ")[0]}</td></tr>'
        for k, label in pairs)
    head_cells = ''.join(f'<th>{label}</th>' for _, label in pairs)

    siblings = [c for c in CITIES
                if c.get('country_en') == city.get('country_en') and c['slug'] != slug]
    sib_links = ''.join(
        f'<li><a href="{SITE}/{lang}/prayer-times/{c["slug"]}/">'
        f'{(c["ar"] if lang == "ar" else c["en"])}</a></li>' for c in siblings[:12])
    all_cities = f'{SITE}/{lang}/prayer-times/'
    ld = json.dumps({'@context': 'https://schema.org', '@type': 'BreadcrumbList',
                     'itemListElement': [
                         {'@type': 'ListItem', 'position': 1,
                          'name': 'الرئيسية' if lang == 'ar' else 'Home',
                          'item': f'{SITE}/{lang}/'},
                         {'@type': 'ListItem', 'position': 2,
                          'name': 'مواقيت الصلاة' if lang == 'ar' else 'Prayer times',
                          'item': all_cities},
                         {'@type': 'ListItem', 'position': 3, 'name': name,
                          'item': canonical}]}, ensure_ascii=False)
    extra_head = f'<script type="application/ld+json">{ld}</script>'
    labels = json.dumps({k: label for k, label in pairs}, ensure_ascii=False)
    clock_js = '<script>' + CLOCK_JS.replace(
        '__TZ__', json.dumps(tz)).replace('__LANG__', json.dumps(lang)
        ).replace('__LABELS__', labels) + '</script>'
    ml = 'ar' if lang == 'ar' else 'en'
    month_rows = ''
    for d in days:
        cls = ' class="today"' if d['_iso'] == today else ''
        g = d['date']['gregorian']
        h = d['date']['hijri']
        month_rows += (f'<tr{cls} data-d="{d["_iso"]}" '
                       f'data-h="{h["day"]} {h["month"][ml]} {h["year"]}">'
                       f'<td>{g["day"]} {month_name}</td>{rows(d)}'
                       f'<td>{h["day"]}</td></tr>')

    if lang == 'ar':
        title = f'مواقيت الصلاة في {name} اليوم وطوال شهر {month_name} {year}'
        desc = (f'مواقيت الصلاة اليوم في {name}، {country}: الفجر {now_row["timings"]["Fajr"].split(" ")[0]} '
                f'والظهر {now_row["timings"]["Dhuhr"].split(" ")[0]} والعصر {now_row["timings"]["Asr"].split(" ")[0]} '
                f'والمغرب {now_row["timings"]["Maghrib"].split(" ")[0]} والعشاء {now_row["timings"]["Isha"].split(" ")[0]}، '
                f'مع جدول الشهر كاملًا واتجاه القبلة.')
        body = f"""
<h1>مواقيت الصلاة في {name}</h1>
<p class="note">{country} · <span id="d-g">{now_row['date']['readable']}</span> · <span id="d-h">{hij['day']} {hij['month']['ar']} {hij['year']} هـ</span> · التوقيت {tz}</p>
<div class="card" id="today-card">
<h2 style="margin-top:0">مواقيت اليوم</h2>
<table><tr><th>الصلاة</th><th>الوقت</th></tr>{today_cells}</table>
<p class="note" id="next" style="margin:8px 0 0"></p>
</div>{clock_js}
<h2>اتجاه القبلة من {name}</h2>
<p>القبلة من {name} على زاوية <strong>{bearing:.1f}°</strong> من الشمال، أي نحو {compass(bearing, 'ar')}. الاتجاه محسوب من إحداثيات المدينة إلى الكعبة في مكة المكرمة.</p>
<h2>جدول مواقيت شهر {month_name} {year}</h2>
<table><tr><th>اليوم</th>{head_cells}<th>هجري</th></tr>{month_rows}</table>
<p class="note">المواقيت محسوبة بطريقة رابطة العالم الإسلامي (method 5) عبر Aladhan API، وقد تختلف دقائق قليلة عن مسجدك بحسب طريقة الحساب المحلية. تطبيق مسلم بلس يعرض المواقيت حسب موقعك تلقائيًا مع تنبيه الأذان.</p>
<h2>مدن أخرى في {country}</h2>
<ul class="grid">{sib_links or '<li><a href="%s">كل المدن</a></li>' % all_cities}</ul>
<p><a href="{all_cities}">مواقيت الصلاة في كل المدن</a> · <a href="{SITE}/ar/tools/">الأدوات الإسلامية</a></p>
"""
    else:
        title = f'Prayer times in {name} today and for {month_name} {year}'
        desc = (f'Prayer times in {name}, {country} today: Fajr {now_row["timings"]["Fajr"].split(" ")[0]}, '
                f'Dhuhr {now_row["timings"]["Dhuhr"].split(" ")[0]}, Asr {now_row["timings"]["Asr"].split(" ")[0]}, '
                f'Maghrib {now_row["timings"]["Maghrib"].split(" ")[0]}, Isha {now_row["timings"]["Isha"].split(" ")[0]}, '
                f'with the full month table and the qibla direction.')
        body = f"""
<h1>Prayer times in {name}</h1>
<p class="note">{country} · <span id="d-g">{now_row['date']['readable']}</span> · <span id="d-h">{hij['day']} {hij['month']['en']} {hij['year']} AH</span> · timezone {tz}</p>
<div class="card" id="today-card">
<h2 style="margin-top:0">Today</h2>
<table><tr><th>Prayer</th><th>Time</th></tr>{today_cells}</table>
<p class="note" id="next" style="margin:8px 0 0"></p>
</div>{clock_js}
<h2>Qibla direction from {name}</h2>
<p>The qibla from {name} is <strong>{bearing:.1f}°</strong> from north, that is towards the {compass(bearing, 'en')}. The bearing is computed from the city's coordinates to the Kaaba in Mecca.</p>
<h2>Prayer times for {month_name} {year}</h2>
<table><tr><th>Date</th>{head_cells}<th>Hijri</th></tr>{month_rows}</table>
<p class="note">Times are computed with the Muslim World League method (method 5) via the Aladhan API and can differ by a few minutes from your local mosque depending on the calculation method it uses. The Muslim Plus app shows times for your own location with the adhan alert.</p>
<h2>Other cities in {country}</h2>
<ul class="grid">{sib_links or '<li><a href="%s">All cities</a></li>' % all_cities}</ul>
<p><a href="{all_cities}">Prayer times in every city</a> · <a href="{SITE}/en/tools/">Islamic tools</a></p>
"""
    write(f'{lang}/prayer-times/{slug}/index.html',
          page(lang, title, desc, body, canonical, alts, extra_head))
    return canonical


def cities_index(lang):
    groups = {}
    for c in CITIES:
        key = c['country_ar'] if lang == 'ar' else c['country_en']
        groups.setdefault(key, []).append(c)
    items = ''
    for country in sorted(groups):
        links = ''.join(
            f'<li><a href="{SITE}/{lang}/prayer-times/{c["slug"]}/">{c["ar"] if lang == "ar" else c["en"]}</a></li>'
            for c in sorted(groups[country], key=lambda x: x['en']))
        items += f'<h2>{country}</h2><ul class="grid">{links}</ul>'
    title = 'مواقيت الصلاة في مدن العالم' if lang == 'ar' else 'Prayer times in cities worldwide'
    desc = ('مواقيت الصلاة اليوم في أهم مدن العالم، محدثة شهريًا، مع اتجاه القبلة لكل مدينة.'
            if lang == 'ar' else
            'Today\'s prayer times in major cities worldwide, refreshed monthly, with the qibla direction for each city.')
    canonical = f'{SITE}/{lang}/prayer-times/'
    alts = {'ar': f'{SITE}/ar/prayer-times/', 'en': f'{SITE}/en/prayer-times/',
            'x-default': f'{SITE}/ar/prayer-times/'}
    body = f'<h1>{title}</h1><p>{desc}</p>{items}'
    write(f'{lang}/prayer-times/index.html', page(lang, title, desc, body, canonical, alts))
    return canonical


def tool_page(lang, slug, title, desc, body):
    canonical = f'{SITE}/{lang}/tools/{slug}/'
    alts = {'ar': f'{SITE}/ar/tools/{slug}/', 'en': f'{SITE}/en/tools/{slug}/',
            'x-default': f'{SITE}/ar/tools/{slug}/'}
    others = ''.join(
        f'<li><a href="{SITE}/{lang}/tools/{m[0]}/">{(m[1] if lang == "ar" else m[2])}</a></li>'
        for m in TOOLS_META if m[0] != slug)
    times = f'{SITE}/{lang}/prayer-times/'
    if lang == 'ar':
        cross = (f'<h2>أدوات أخرى</h2><ul class="grid">{others}</ul>'
                 f'<p><a href="{times}">مواقيت الصلاة في مدن العالم</a> · '
                 f'<a href="{APP}/">تطبيق مسلم بلس</a></p>')
        crumb = ['الرئيسية', 'الأدوات']
    else:
        cross = (f'<h2>Other tools</h2><ul class="grid">{others}</ul>'
                 f'<p><a href="{times}">Prayer times in cities worldwide</a> · '
                 f'<a href="{APP}/">the Muslim Plus app</a></p>')
        crumb = ['Home', 'Tools']
    ld = json.dumps({'@context': 'https://schema.org', '@type': 'BreadcrumbList',
                     'itemListElement': [
                         {'@type': 'ListItem', 'position': 1, 'name': crumb[0],
                          'item': f'{SITE}/{lang}/'},
                         {'@type': 'ListItem', 'position': 2, 'name': crumb[1],
                          'item': f'{SITE}/{lang}/tools/'},
                         {'@type': 'ListItem', 'position': 3, 'name': title,
                          'item': canonical}]}, ensure_ascii=False)
    extra = f'<script type="application/ld+json">{ld}</script>'
    write(f'{lang}/tools/{slug}/index.html',
          page(lang, title, desc, body + cross, canonical, alts, extra))
    return canonical


TOOLS_META = [
    ('hijri-calendar', 'التقويم الهجري', 'Hijri calendar',
     'تحويل التاريخ الهجري والميلادي ومعرفة الشهر الهجري اليوم.',
     "Convert between Hijri and Gregorian dates and see today's Hijri date."),
    ('qibla', 'اتجاه القبلة', 'Qibla direction',
     'اتجاه القبلة من مدينتك بالدرجات وشرح طريقة الحساب.',
     'The qibla direction from your city in degrees, with how it is computed.'),
    ('zakat', 'حاسبة الزكاة', 'Zakat calculator',
     'احسب زكاة المال والذهب والفضة بنصاب اليوم.',
     "Work out zakat on cash, gold and silver against today's nisab."),
    ('inheritance', 'حاسبة المواريث', 'Inheritance calculator',
     'توزيع التركة على الورثة حسب الفروض الشرعية.',
     'Distribute an estate among heirs by the fixed shares.'),
    ('tasbih', 'المسبحة الإلكترونية', 'Digital tasbih',
     'عدّ التسبيح والاستغفار مع حفظ العدد في متصفحك.',
     'Count tasbih and istighfar, kept in your browser.'),
]


def tools_index(lang):
    items = ''.join(
        f'<li><a href="{SITE}/{lang}/tools/{m[0]}/">{(m[1] if lang == "ar" else m[2])}</a></li>'
        for m in TOOLS_META)
    title = 'أدوات إسلامية' if lang == 'ar' else 'Islamic tools'
    desc = ('حاسبات وأدوات إسلامية مجانية: التقويم الهجري، القبلة، الزكاة، المواريث، والمسبحة.'
            if lang == 'ar' else
            'Free Islamic tools: Hijri calendar, qibla, zakat, inheritance and a digital tasbih.')
    canonical = f'{SITE}/{lang}/tools/'
    alts = {'ar': f'{SITE}/ar/tools/', 'en': f'{SITE}/en/tools/', 'x-default': f'{SITE}/ar/tools/'}
    body = f'<h1>{title}</h1><ul class="grid">{items}</ul>'
    write(f'{lang}/tools/index.html', page(lang, title, desc, body, canonical, alts))
    return canonical


def home_page(lang):
    title = 'مسلم بلس — مواقيت الصلاة والأدوات الإسلامية' if lang == 'ar' else \
        'Muslim Plus — prayer times and Islamic tools'
    desc = ('مواقيت الصلاة في مدن العالم وأدوات إسلامية مجانية: التقويم الهجري، القبلة، الزكاة، المواريث.'
            if lang == 'ar' else
            'Prayer times for cities worldwide and free Islamic tools: Hijri calendar, qibla, zakat, inheritance.')
    canonical = f'{SITE}/{lang}/'
    alts = {'ar': f'{SITE}/ar/', 'en': f'{SITE}/en/', 'x-default': f'{SITE}/ar/'}
    if lang == 'ar':
        body = f"""<h1>مواقيت الصلاة والأدوات الإسلامية</h1>
<p>مواقيت الصلاة اليوم في أهم مدن العالم، محسوبة بالطريقة الشرعية ومحدّثة شهريًا، وأدوات مجانية تحتاجها كل يوم.</p>
<ul class="grid"><li><a href="{SITE}/ar/prayer-times/">مواقيت الصلاة</a></li><li><a href="{SITE}/ar/tools/">الأدوات</a></li></ul>"""
    else:
        body = f"""<h1>Prayer times and Islamic tools</h1>
<p>Today's prayer times in major cities worldwide, computed for the current month, plus free tools you use every day.</p>
<ul class="grid"><li><a href="{SITE}/en/prayer-times/">Prayer times</a></li><li><a href="{SITE}/en/tools/">Tools</a></li></ul>"""
    write(f'{lang}/index.html', page(lang, title, desc, body, canonical, alts))
    return canonical


def main():
    limit = None
    if '--limit' in sys.argv:
        limit = int(sys.argv[sys.argv.index('--limit') + 1])
    cities = CITIES[:limit] if limit else CITIES
    now = datetime.now(timezone.utc)
    urls = []
    first = month_data(cities[0], now.year, now.month)['data'][0]
    today_hijri = f"{first['date']['hijri']['day']} {first['date']['hijri']['month']['ar']} {first['date']['hijri']['year']} هـ"
    today_greg = first['date']['readable']
    for c in CITIES:
        b = qibla(c['lat'], c['lon'])
        c['bearing'] = b
        c['dir_ar'] = compass(b, 'ar')
        c['dir_en'] = compass(b, 'en')
    for lang in ('ar', 'en'):
        urls.append(home_page(lang))
        urls.append(cities_index(lang))
        urls.append(tools_index(lang))
        urls.extend(toolmod.build_all(lang, tool_page, CITIES, today_hijri, today_greg))
    built = []
    for c in cities:
        data = month_data(c, now.year, now.month)
        if data is None:
            continue
        built.append(c)
        for lang in ('ar', 'en'):
            urls.append(city_page(c, lang, data))
    # redirect root to Arabic home
    write('index.html', f"""<!doctype html><html lang="ar"><head><meta charset="utf-8">
<title>Muslim Plus</title><link rel="canonical" href="{SITE}/ar/">
<meta http-equiv="refresh" content="0;url={SITE}/ar/"><meta name="robots" content="noindex">
</head><body><a href="{SITE}/ar/">مسلم بلس</a></body></html>""")
    today = now.date().isoformat()
    entries = ''.join(
        f'<url><loc>{u}</loc><lastmod>{today}</lastmod><changefreq>daily</changefreq></url>'
        for u in urls)
    write('sitemap.xml',
          f'<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">{entries}</urlset>')
    write('robots.txt', f'User-agent: *\nAllow: /\nSitemap: {SITE}/sitemap.xml\n')
    print(json.dumps({'pages': len(urls) + 1, 'cities': len(built),
                      'month': f'{now.year}-{now.month:02d}'}))


if __name__ == '__main__':
    main()
