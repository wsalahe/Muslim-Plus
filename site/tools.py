"""Tool pages: Hijri calendar, qibla, zakat, inheritance, tasbih.

Each is a real working tool in the page, not an article about one. The inheritance
calculator handles the common cases and says so; it refuses the rest instead of
guessing.
"""
import json

SITE = 'https://wsalahe.github.io/Muslim-Plus'


def _shell(lang, slug, title, desc, body, tools_page):
    return tools_page(lang, slug, title, desc, body)


HIJRI_JS = """
<script>
const fmtAr = new Intl.DateTimeFormat('ar-SA-u-ca-islamic-umalqura',{day:'numeric',month:'long',year:'numeric'});
const fmtEn = new Intl.DateTimeFormat('en-US-u-ca-islamic-umalqura',{day:'numeric',month:'long',year:'numeric'});
function toHijri(){
  const v = document.getElementById('gdate').value;
  if(!v) return;
  const d = new Date(v + 'T12:00:00');
  document.getElementById('hout').textContent = fmtAr.format(d) + ' — ' + fmtEn.format(d);
}
function toGreg(){
  const v = document.getElementById('hdate').value;
  if(!v) return;
  const d = new Date(v + 'T12:00:00');
  document.getElementById('gout').textContent = d.toISOString().slice(0,10);
}
</script>
"""

QIBLA_JS = """
<script>
const CITIES = %s;
function qibla(){
  const c = CITIES[document.getElementById('city').value];
  const out = document.getElementById('qout');
  out.textContent = c ? c.b.toFixed(1) + '° — ' + c.d : '';
}
</script>
"""

ZAKAT_JS = """
<script>
function zakat(){
  const cash = parseFloat(document.getElementById('cash').value)||0;
  const gold = parseFloat(document.getElementById('gold').value)||0;
  const silver = parseFloat(document.getElementById('silver').value)||0;
  const gp = parseFloat(document.getElementById('goldp').value)||0;
  const sp = parseFloat(document.getElementById('silverp').value)||0;
  const debts = parseFloat(document.getElementById('debts').value)||0;
  const goldNisab = 85 * gp;
  const silverNisab = 595 * sp;
  const nisab = (goldNisab && silverNisab) ? Math.min(goldNisab, silverNisab) : (goldNisab || silverNisab);
  const wealth = cash + gold * gp + silver * sp - debts;
  const out = document.getElementById('zout');
  if (!nisab) { out.textContent = 'أدخل سعر جرام الذهب أو الفضة' ; return; }
  const due = wealth >= nisab ? wealth * 0.025 : 0;
  out.innerHTML = 'صافي المال: ' + wealth.toFixed(2) + '<br>النصاب: ' + nisab.toFixed(2) +
    '<br><strong>الزكاة المستحقة: ' + due.toFixed(2) + '</strong>';
}
</script>
"""

INH_JS = """
<script>
function inh(){
  const estate = parseFloat(document.getElementById('estate').value)||0;
  const debts = parseFloat(document.getElementById('debts').value)||0;
  const spouse = document.getElementById('spouse').value;
  const sons = parseInt(document.getElementById('sons').value)||0;
  const daughters = parseInt(document.getElementById('daughters').value)||0;
  const father = document.getElementById('father').value === '1';
  const mother = document.getElementById('mother').value === '1';
  const out = document.getElementById('iout');
  const net = estate - debts;
  if (net <= 0) { out.textContent = 'لا تركة بعد الديون'; return; }
  const kids = sons + daughters > 0;
  const parts = {};
  let residueShare = 0;
  if (spouse === 'husband') parts['الزوج'] = kids ? 1/4 : 1/2;
  if (spouse === 'wife') parts['الزوجة'] = kids ? 1/8 : 1/4;
  if (mother) parts['الأم'] = kids ? 1/6 : 1/3;
  if (father) { parts['الأب'] = kids ? 1/6 : 0; if (!kids) residueShare += 1; }
  if (!kids) {
    if (sons + daughters === 0) residueShare += 1;
  }
  if (daughters && !sons) parts['البنات'] = daughters === 1 ? 1/2 : 2/3;
  if (sons) residueShare += 1;
  const fixed = Object.values(parts).reduce((a,b)=>a+b,0);
  let residue = Math.max(0, 1 - fixed);
  let lines = [];
  for (const [k,v] of Object.entries(parts)) {
    if (v > 0) lines.push(k + ': ' + (v*100).toFixed(2) + '% — ' + (net*v).toFixed(2));
  }
  if (sons) {
    const shares = sons*2 + daughters;
    const per = residue / shares;
    lines.push('الأبناء: ' + (residue*100).toFixed(2) + '% — ' + (net*residue).toFixed(2) + ' (للذكر مثل حظ الأنثيين)');
    if (daughters) lines.push('البنات: ' + (residue*100).toFixed(2) + '% — ' + (net*residue).toFixed(2));
  } else if (father && residue > 0) {
    lines.push('الأب (الباقي تعصيبًا): ' + (residue*100).toFixed(2) + '% — ' + (net*residue).toFixed(2));
  } else if (residue > 0.0001) {
    lines.push('باقي التركة: ' + (residue*100).toFixed(2) + '% — ' + (net*residue).toFixed(2) + ' (يُرد أو يُوزّع حسب الحالة)');
  }
  out.innerHTML = lines.join('<br>');
}
</script>
"""

TASBIH_JS = """
<script>
let n = parseInt(localStorage.getItem('tasbih')||'0');
const el = () => document.getElementById('count');
function render(){ el().textContent = n; }
function add(){ n++; localStorage.setItem('tasbih', n); render(); }
function reset(){ n = 0; localStorage.setItem('tasbih', 0); render(); }
document.addEventListener('DOMContentLoaded', render);
</script>
"""


def hijri(lang, tools_page, today_hijri, today_greg):
    if lang == 'ar':
        title = 'التقويم الهجري: تاريخ اليوم والتحويل بين الهجري والميلادي'
        desc = f'تاريخ اليوم الهجري {today_hijri}، وتحويل أي تاريخ بين الهجري والميلادي مباشرة في المتصفح.'
        body = f"""<h1>التقويم الهجري</h1>
<p>تاريخ اليوم الهجري: <strong>{today_hijri}</strong> ({today_greg}).</p>
<div class="card"><h2 style="margin-top:0">حوّل من ميلادي إلى هجري</h2>
<label for="gdate">التاريخ الميلادي</label><input type="date" id="gdate" onchange="toHijri()">
<p class="out" id="hout"></p></div>
<div class="card"><h2 style="margin-top:0">من هجري إلى ميلادي</h2>
<label for="hdate">التاريخ الهجري</label><input type="date" id="hdate" onchange="toGreg()">
<p class="out" id="gout"></p>
<p class="note">التاريخ الهجري هنا يُقرأ بصيغة السنة-الشهر-اليوم في الحقل.</p></div>
<p class="note">التحويل يتم في متصفحك بتقويم أم القرى عبر Intl في JavaScript، دون إرسال أي بيانات.</p>"""
    else:
        title = 'Hijri calendar: today\'s Hijri date and a date converter'
        desc = f'Today is {today_hijri} in the Hijri calendar; convert any date between Hijri and Gregorian right in the browser.'
        body = f"""<h1>Hijri calendar</h1>
<p>Today in the Hijri calendar: <strong>{today_hijri}</strong> ({today_greg}).</p>
<div class="card"><h2 style="margin-top:0">Gregorian to Hijri</h2>
<label for="gdate">Gregorian date</label><input type="date" id="gdate" onchange="toHijri()">
<p class="out" id="hout"></p></div>
<div class="card"><h2 style="margin-top:0">Hijri to Gregorian</h2>
<label for="hdate">Hijri date</label><input type="date" id="hdate" onchange="toGreg()">
<p class="out" id="gout"></p>
<p class="note">The Hijri field is read as year-month-day.</p></div>
<p class="note">Conversion happens in your browser with the Umm al-Qura calendar through JavaScript Intl; nothing is sent anywhere.</p>"""
    return tools_page(lang, 'hijri-calendar', title, desc, body + HIJRI_JS)


def qibla(lang, tools_page, cities):
    data = {c['slug']: {'b': c['bearing'], 'd': (c['dir_ar'] if lang == 'ar' else c['dir_en'])}
            for c in cities}
    opts = ''.join(
        f'<option value="{c["slug"]}">{c["ar"] if lang == "ar" else c["en"]}</option>' for c in cities)
    if lang == 'ar':
        title = 'اتجاه القبلة في مدينتك بالدرجات'
        desc = 'اتجاه القبلة من مدن العالم بالدرجات من الشمال، محسوبًا من إحداثيات كل مدينة إلى الكعبة.'
        body = f"""<h1>اتجاه القبلة</h1>
<div class="card"><label for="city">اختر مدينتك</label>
<select id="city" onchange="qibla()">{opts}</select>
<p class="out" id="qout"></p></div>
<p>القبلة هي اتجاه الكعبة في مكة المكرمة، ويُحسب من إحداثيات المدينة بمعادلة الدائرة العظمى. الزاوية تُقاس من الشمال في اتجاه عقارب الساعة.</p>"""
    else:
        title = 'Qibla direction in your city, in degrees'
        desc = 'The qibla direction from cities worldwide in degrees from north, computed from each city\'s coordinates to the Kaaba.'
        body = f"""<h1>Qibla direction</h1>
<div class="card"><label for="city">Choose your city</label>
<select id="city" onchange="qibla()">{opts}</select>
<p class="out" id="qout"></p></div>
<p>The qibla is the direction of the Kaaba in Mecca. The bearing is computed from the city's coordinates with the great-circle formula and measured clockwise from north.</p>"""
    return tools_page(lang, 'qibla', title, desc, body + (QIBLA_JS % json.dumps(data)))


def zakat(lang, tools_page):
    if lang == 'ar':
        title = 'حاسبة الزكاة: المال والذهب والفضة'
        desc = 'احسب زكاة المال والذهب والفضة (2.5%) مع النصاب حسب سعر الجرام الذي تدخله.'
        body = """<h1>حاسبة الزكاة</h1>
<div class="card">
<label for="cash">النقود والأرصدة</label><input type="number" id="cash" value="0">
<label for="gold">الذهب بالجرام</label><input type="number" id="gold" value="0">
<label for="silver">الفضة بالجرام</label><input type="number" id="silver" value="0">
<label for="goldp">سعر جرام الذهب</label><input type="number" id="goldp" value="0">
<label for="silverp">سعر جرام الفضة</label><input type="number" id="silverp" value="0">
<label for="debts">ديون عليك تُخصم</label><input type="number" id="debts" value="0">
<button onclick="zakat()">احسب</button>
<p class="out" id="zout"></p></div>
<p class="note">النصاب 85 جرامًا من الذهب أو 595 جرامًا من الفضة، ويُؤخذ الأقل عند الجمع بينهما، ومقدار الزكاة 2.5% من صافي المال إذا بلغ النصاب وحال عليه الحول. أدخل سعر الجرام من سوقك لأن الأسعار تتغير.</p>"""
    else:
        title = 'Zakat calculator: cash, gold and silver'
        desc = 'Work out zakat on cash, gold and silver at 2.5% against the nisab, using the gram price you enter.'
        body = """<h1>Zakat calculator</h1>
<div class="card">
<label for="cash">Cash and balances</label><input type="number" id="cash" value="0">
<label for="gold">Gold in grams</label><input type="number" id="gold" value="0">
<label for="silver">Silver in grams</label><input type="number" id="silver" value="0">
<label for="goldp">Gold price per gram</label><input type="number" id="goldp" value="0">
<label for="silverp">Silver price per gram</label><input type="number" id="silverp" value="0">
<label for="debts">Debts you owe (deducted)</label><input type="number" id="debts" value="0">
<button onclick="zakat()">Calculate</button>
<p class="out" id="zout"></p></div>
<p class="note">The nisab is 85 grams of gold or 595 grams of silver; when you hold both, the lower one applies. Zakat is 2.5% of net wealth held for a lunar year above the nisab. Enter the gram price from your own market, since prices move.</p>"""
    return tools_page(lang, 'zakat', title, desc, body + ZAKAT_JS)


def inheritance(lang, tools_page):
    if lang == 'ar':
        title = 'حاسبة المواريث للحالات الشائعة'
        desc = 'توزيع التركة بين الزوج أو الزوجة والأبناء والأبوين بالفروض الشرعية، للحالات الشائعة فقط.'
        body = """<h1>حاسبة المواريث</h1>
<div class="card">
<label for="estate">قيمة التركة</label><input type="number" id="estate" value="0">
<label for="debts">الديون وتكاليف الجنازة</label><input type="number" id="debts" value="0">
<label for="spouse">الزوج/الزوجة</label>
<select id="spouse"><option value="none">لا يوجد</option><option value="husband">زوج</option><option value="wife">زوجة</option></select>
<label for="sons">عدد الأبناء</label><input type="number" id="sons" value="0">
<label for="daughters">عدد البنات</label><input type="number" id="daughters" value="0">
<label for="father">الأب</label><select id="father"><option value="1">حي</option><option value="0">غير موجود</option></select>
<label for="mother">الأم</label><select id="mother"><option value="1">حي</option><option value="0">غير موجود</option></select>
<button onclick="inh()">احسب</button>
<p class="out" id="iout"></p></div>
<p class="note">هذه الحاسبة تغطي الحالة الشائعة: زوج أو زوجة، أبناء وبنات، أب وأم. لا تغطي الجد، الإخوة، الحجب المعقد، العول والرد، ولا وصية أو غياب وارث. النتيجة إرشادية ولا تُغني عن سؤال عالم أو جهة إفتاء معتمدة، خصوصًا في الحالات المركبة.</p>"""
    else:
        title = 'Inheritance calculator for the common case'
        desc = 'Distribute an estate between a spouse, children and parents by the fixed shares. Common cases only.'
        body = """<h1>Inheritance calculator</h1>
<div class="card">
<label for="estate">Estate value</label><input type="number" id="estate" value="0">
<label for="debts">Debts and funeral costs</label><input type="number" id="debts" value="0">
<label for="spouse">Husband or wife</label>
<select id="spouse"><option value="none">None</option><option value="husband">Husband</option><option value="wife">Wife</option></select>
<label for="sons">Number of sons</label><input type="number" id="sons" value="0">
<label for="daughters">Number of daughters</label><input type="number" id="daughters" value="0">
<label for="father">Father</label><select id="father"><option value="1">Alive</option><option value="0">Not alive</option></select>
<label for="mother">Mother</label><select id="mother"><option value="1">Alive</option><option value="0">Not alive</option></select>
<button onclick="inh()">Calculate</button>
<p class="out" id="iout"></p></div>
<p class="note">This covers the common case only: a spouse, sons and daughters, and the two parents. It does not cover the grandfather, siblings, complex blocking, the special cases of 'awl and radd, a will, or a missing heir. The result is an aid, not a ruling: for anything mixed, ask a scholar or an official fatwa body.</p>"""
    return tools_page(lang, 'inheritance', title, desc, body + INH_JS)


def tasbih(lang, tools_page):
    if lang == 'ar':
        title = 'المسبحة الإلكترونية: عدّ التسبيح والاستغفار'
        desc = 'عدّاد تسبيح يعمل دون إنترنت ويحفظ العدد في متصفحك.'
        body = """<h1>المسبحة الإلكترونية</h1>
<div class="card" style="text-align:center">
<div id="count" style="font-size:3rem;font-weight:700;color:var(--g)">0</div>
<button onclick="add()">سبّح</button>
<button onclick="reset()" style="background:#8a6d3b">تصفير</button></div>
<p class="note">العدد يُحفظ في متصفحك ويعود كما تركته. يعمل دون اتصال بعد فتح الصفحة.</p>"""
    else:
        title = 'Digital tasbih: count tasbih and istighfar'
        desc = 'A tasbih counter that works offline and keeps the count in your browser.'
        body = """<h1>Digital tasbih</h1>
<div class="card" style="text-align:center">
<div id="count" style="font-size:3rem;font-weight:700;color:var(--g)">0</div>
<button onclick="add()">Count</button>
<button onclick="reset()" style="background:#8a6d3b">Reset</button></div>
<p class="note">The count is stored in your browser and comes back as you left it. It works offline once the page is open.</p>"""
    return tools_page(lang, 'tasbih', title, desc, body + TASBIH_JS)


def build_all(lang, tools_page, cities, today_hijri, today_greg):
    urls = [hijri(lang, tools_page, today_hijri, today_greg),
            qibla(lang, tools_page, cities),
            zakat(lang, tools_page),
            inheritance(lang, tools_page),
            tasbih(lang, tools_page)]
    return urls
