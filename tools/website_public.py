"""Writes the public Crown 96 website pages: website/index.html, download.html, updates.html.

Change the words here, then run:  python3 -I tools/website_public.py
Update notes live in website/updates.json (newest first); this script turns them into
updates.html and shows the newest one on the home page. Every text has English + Arabic.
"""
import html
import json
import os
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "website")
CUR = ' aria-current="page"'


def L(en, ar, tag="span"):
    return '<%s class="l-en">%s</%s><%s class="l-ar" hidden>%s</%s>' % (tag, en, tag, tag, ar, tag)


SITE = "https://crownbot.app/"


def head(title, title_ar, desc, page, url=None, image="img/hero_wide.jpg", up=""):
    """The top of a page. url = its address when that is not <page>.html; up = "../" for a page in a folder."""
    if url is None:
        url = "" if page == "home" else page + ".html"
    c = {p: (CUR if p == page else "") for p in ("home", "updates", "download", "shop", "support", "events")}
    return '''<!DOCTYPE html>
<html lang="en" dir="ltr">
<head>
<meta charset="utf-8">%(base)s
<meta name="viewport" content="width=device-width, initial-scale=1">
<title data-ar="%(tar)s">%(t)s</title>
<meta name="description" content="%(d)s">
<meta property="og:title" content="%(t)s">
<meta property="og:description" content="%(d)s">
<meta property="og:image" content="%(img)s">
<meta property="og:url" content="%(url)s">
<meta name="twitter:card" content="summary_large_image">
<link rel="canonical" href="%(url)s">
<meta name="theme-color" content="#5a2038">
<link rel="icon" href="favicon.png?v=2">
<link rel="apple-touch-icon" href="apple-touch-icon.png">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Alegreya+Sans:wght@500;700&family=Cinzel:wght@700&family=Noto+Kufi+Arabic:wght@500;700&display=swap" rel="stylesheet">
<link rel="stylesheet" href="site.css">
<script src="site.js" defer></script>
<script src="motion.js" defer></script>
<script src="extras.js" defer></script>
</head>
<body>
<header class="top">
  <a class="brand" href="./">CROWN 96<small>%(tag)s</small></a>
  <nav class="links" aria-label="Site">
    <a href="./"%(h)s>%(n_h)s</a>
    <a href="events.html"%(ev)s>%(n_e)s</a>
    <a href="updates.html"%(u)s>%(n_u)s</a>
    <a href="shop.html"%(sh)s>%(n_s)s</a>
    <a href="account.html">%(n_a)s</a>
    <a class="cta" href="download.html"%(dl)s>%(n_d)s</a>
    <button class="lang" id="lang" type="button">العربية</button>
  </nav>
</header>
''' % dict(base='\n<base href="%s">' % up if up else "", img=SITE + image, url=SITE + url, t=html.escape(title), tar=html.escape(title_ar), d=html.escape(desc),
           tag=L("WAR OF CIVILIZATIONS", "حرب الحضارات"),
           ev=c["events"], n_e=L("Events", "الأحداث"),
           h=c["home"], u=c["updates"], dl=c["download"], sh=c["shop"], n_s=L("Shop", "المتجر"),
           n_h=L("Home", "الرئيسية"), n_u=L("Updates", "التحديثات"),
           n_a=L("Account", "الحساب"), n_d=L("Download", "تنزيل"))


FOOT = '''<footer>
  <nav aria-label="More">
    <a href="download.html">%s</a>
    <a href="events.html">%s</a>
    <a href="champions.html">%s</a>
    <a href="quiz.html">%s</a>
    <a href="compare.html">%s</a>
    <a href="updates.html">%s</a>
    <a href="shop.html">%s</a>
    <a href="account.html">%s</a>
    <a href="terms.html">%s</a>
    <a href="privacy.html">%s</a>
    <a href="support.html">%s</a>
  </nav>
  %s
</footer>
</body>
</html>
''' % (L("Download", "تنزيل"), L("Events", "الأحداث"), L("Champions", "الأبطال"), L("Which commander are you?", "أي قائد أنت؟"), L("Compare commanders", "قارن القادة"), L("Updates", "التحديثات"), L("Shop", "المتجر"), L("Account", "الحساب"),
       L("Terms", "الشروط"), L("Privacy", "الخصوصية"), L("Support", "الدعم"),
       L("&copy; 2027 Crown 96. All rights reserved.", "&copy; 2027 Crown 96. جميع الحقوق محفوظة."))

GP = ('<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="#34a853" d="M3.6 2.2 13.4 12l-9.8 9.8c-.4-.2-.6-.6-.6-1.1V3.3c0-.5.2-.9.6-1.1z"/>'
      '<path fill="#fbbc04" d="m16.8 8.6-3.4 3.4 3.4 3.4 3.9-2.2c.8-.5.8-1.7 0-2.2z"/><path fill="#ea4335" d="M13.4 12 3.6 21.8c.3.2.8.2 1.2 0l12-6.4z"/>'
      '<path fill="#4285f4" d="M4.8 2.2c-.4-.2-.9-.2-1.2 0L13.4 12l3.4-3.4z"/></svg>')
AP = ('<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="#f6e3b4" d="M16.4 12.6c0-2.4 2-3.5 2-3.6-1.1-1.6-2.8-1.8-3.4-1.8-1.4-.1-2.8.9-3.5.9s-1.9-.9-3.1-.8C6.8 7.3 5.3 8.2 4.5 9.6c-1.7 2.9-.4 7.2 1.2 9.6.8 1.2 1.7 2.4 3 2.4 1.2-.1 1.7-.8 3.1-.8s1.9.8 3.1.8c1.3 0 2.1-1.2 2.9-2.3.9-1.3 1.3-2.6 1.3-2.7 0 0-2.6-1-2.7-4zM14.1 5.5c.6-.8 1.1-1.9 1-3-.9 0-2.1.6-2.7 1.4-.6.7-1.1 1.8-1 2.9 1 .1 2.1-.5 2.7-1.3z"/></svg>')

# Store links: Yahya (Dec 18): show the buttons, do not link Google Play yet.
# When the game is live, put its URL here and the button becomes a real link.
LINKS = {"play": "", "appstore": ""}


def store(key, icon, small_en, small_ar, name):
    inner = '%s<span><small>%s</small><b>%s</b></span>' % (icon, L(small_en, small_ar), name)
    if LINKS[key]:
        return '<a class="store live" href="%s" rel="noopener">%s</a>' % (html.escape(LINKS[key]), inner)
    return '<span class="store" role="img" aria-label="%s">%s</span>' % (name, inner)


def stores(center=False):
    return '<div class="stores"%s>%s%s</div>' % (
        ' style="justify-content:center"' if center else "",
        store("play", GP, "GET IT ON", "متوفر على", "Google Play"),
        store("appstore", AP, "DOWNLOAD ON THE", "حمّل من", "App Store"))


def feat(img, h_en, h_ar, p_en, p_ar):
    return ('<article class="feat"><img src="img/%s_s.jpg" srcset="img/%s_s.jpg 600w, img/%s_m.webp 900w" '
            'sizes="(max-width: 640px) 74vw, 360px" alt="" loading="lazy" width="600" height="338">'
            '<div><h3>%s</h3><p>%s</p></div></article>') % (img, img, img, L(h_en, h_ar), L(p_en, p_ar))


def page_of(m):
    return "commanders/%s.html" % m["id"].replace("_", "-")


def has(path):
    return os.path.exists(os.path.join(ROOT, path))


def film(name, cls="film"):
    """A short battle film without sound; film.js loads it when it comes into view."""
    return ('<video class="%s" data-src="img/film/%s.mp4" poster="img/film/%s.jpg" muted loop playsinline preload="none" width="960" height="540"></video>'
            % (cls, name, name))


SHARE = ('<button type="button" class="btn plain share"><svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2" '
         'stroke-linecap="round" stroke-linejoin="round" d="M12 15V4m0 0L8 8m4-4 4 4M5 13v6h14v-6"/></svg><span class="a">%s</span><span class="b">%s</span></button>'
         % (L("Share", "مشاركة"), L("Link copied", "نُسخ الرابط")))


def commander_page(c, m, others):
    """One page for each commander, made to be shared and to be found."""
    t_en, t_ar = m.get("t_en", ""), m.get("t_ar", "")
    desc = m.get("s_en") or "%s, a commander of %s in Crown 96: War of Civilizations." % (m["en"], c["en"])
    og = "img/commander/%s.jpg" % m["id"]
    s = head("%s%s | Crown 96" % (m["en"], ", " + t_en if t_en else ""), "%s%s | Crown 96" % (m["ar"], "، " + t_ar if t_ar else ""),
             desc, "commander", url=page_of(m), image=og, up="../")
    rows = "<dt>%s</dt><dd>%s</dd>" % (L("Civilization", "الحضارة"), L(c["en"], c["ar"]))
    rows += "<dt>%s</dt><dd>%s</dd>" % (L("Weapon", "السلاح"), L(m["w_en"], m["w_ar"]))
    if m.get("u"):
        rows += "<dt>%s</dt><dd>%s</dd>" % (L("Ultimate", "الضربة الخاصة"), L(m["u"], m["u_ar"]))
    s += ('<main class="wide cmdr">\n<section class="who-top" style="--land:url(img/civ/city_%s.jpg)"><img src="img/commander/%s_card.jpg" alt="%s" width="540" height="960">'
          '<div><small>%s</small><h1>%s</h1>%s%s<dl>%s</dl><div class="acts"><a class="btn" href="download.html">%s</a>%s<a class="btn plain" href="compare.html#%s">%s</a></div></div></section>\n') % (
        c["id"], m["id"], html.escape(m["en"]), L(c["en"], c["ar"]), L(m["en"], m["ar"]),
        '<p class="t">%s</p>' % L(t_en, t_ar) if t_en else "",
        '<p class="story">%s</p>' % L(m["s_en"], m["s_ar"]) if m.get("s_en") else "", rows,
        L("Play the game", "العب اللعبة"), SHARE, m["id"].replace("_", "-"), L("Compare", "قارن"))
    if has("3d/%s.glb" % m["id"]):
        s += turn3d(c, m)
    if m.get("u") and has("img/film/%s.mp4" % m["id"]):
        s += '<section class="sec"><h2>%s</h2>%s</section>\n' % (L(m["u"], m["u_ar"]), film(m["id"]))
    if others:
        s += '<section class="sec"><h2>%s</h2><div class="men">%s</div></section>\n' % (
            L("More commanders", "قادة آخرون"),
            "".join('<a href="%s"><img src="img/civ/c_%s.jpg" alt="" loading="lazy" width="432" height="768"><b>%s</b></a>' % (page_of(o), o["id"], L(o["en"], o["ar"])) for o in others))
    s += "</main>\n" + FOOT.replace("</body>", '<script src="film.js" defer></script>\n</body>')
    write(page_of(m), s)


EVENTS = [
    ("boss", "World Boss", "الزعيم العالمي",
     "Every player fights the same giant. You have one minute and three fights a day, and all the damage comes off one shared health bar.",
     "كل اللاعبين يقاتلون العملاق نفسه. لك دقيقة واحدة وثلاث معارك في اليوم، وكل الضرر يُخصم من شريط حياة واحد مشترك.",
     "Prizes for everyone who fought when he falls, and a rare one for the ten who hit hardest.",
     "جوائز لكل من قاتل عندما يسقط، وجائزة نادرة لأقوى عشرة."),
    ("civ", "Civilization War", "حرب الحضارات",
     "Fight for your civilization. Every win adds to its points, and the whole table moves together.",
     "قاتل من أجل حضارتك. كل فوز يزيد نقاطها، والجدول كله يتحرك معًا.",
     "Prizes by your civilization's place and by what you did for it.",
     "الجوائز حسب مركز حضارتك وما قدمته لها."),
    ("wheel", "Lucky Wheel", "عجلة الحظ",
     "Open every Friday, each time for another civilization. The first spin is free, and battles you win give tickets for more.",
     "تفتح كل جمعة، وفي كل مرة لحضارة مختلفة. الدورة الأولى مجانية، والمعارك التي تكسبها تعطيك تذاكر للمزيد.",
     "Gold, keys, shards, gems, and the chances are shown in the game.",
     "ذهب ومفاتيح وشظايا وجواهر، والنسب معروضة داخل اللعبة."),
    ("range", "Archery Range", "ميدان الرماية",
     "For commanders with a bow. Hit the moving targets for sixty seconds, three tries a day.",
     "لأصحاب القادة الرماة. أصب الأهداف المتحركة خلال ستين ثانية، ولك ثلاث محاولات في اليوم.",
     "Gold, repair materials, whetstones and weapon blueprints.",
     "ذهب ومواد إصلاح وأحجار شحذ ومخططات أسلحة."),
]


def event_card(e, civs):
    i, en, ar, d_en, d_ar, p_en, p_ar = e
    extra = ""
    if i == "wheel":
        extra = '<p class="civline">%s %s</p>' % (L("Civilization of this wheel:", "حضارة هذه العجلة:"), "".join(
            '<b data-wheelciv="%s" hidden>%s</b>' % (c["id"], L(c["en"], c["ar"])) for c in civs))
    return ('<article class="ev" data-ev="%s"><img src="img/ev/%s.jpg" alt="" loading="lazy" width="960" height="540"><div><span class="state"></span><h2>%s</h2>'
            '<p class="left"></p><p>%s</p><p class="prize">%s</p>%s<p class="when"></p></div></article>') % (i, i, L(en, ar), L(d_en, d_ar), L(p_en, p_ar), extra)


def civ_card(c):
    """A civilization: its card opens a window with its land and its commanders (civs.json;
    the pictures come from tools/website_art.py)."""
    return ('<button type="button" class="civ atropos" data-civ="%s"><span class="atropos-scale"><span class="atropos-rotate"><span class="atropos-inner">'
            '<img class="back" src="img/civ/back_%s.jpg" alt="" loading="lazy" width="432" height="768" data-atropos-offset="-3">'
            '<img class="man" src="img/civ/man_%s.webp" alt="" loading="lazy" width="432" height="768" data-atropos-offset="5">'
            '<b data-atropos-offset="2">%s</b></span></span></span></button>') % (c["id"], c["id"], c["id"], L(c["en"], c["ar"]))


def journey(civs):
    """The civilizations one after another while the visitor scrolls (extras.js + GSAP). Hidden without motion."""
    s = '<section class="journey" aria-label="The civilizations" style="--n:%d"><div class="view">' % len(civs)
    for c in civs:
        s += ('<article class="land"><img class="city" data-src="img/civ/city_%s.jpg" alt="" width="768" height="384"><img class="man" data-src="img/civ/man_%s.webp" alt="" width="432" height="768">'
              '<div class="say"><h3>%s</h3><p>%s</p><button type="button" class="btn" data-open="%s">%s</button></div></article>') % (
            c["id"], c["id"], L(c["en"], c["ar"]), L(c["d_en"], c["d_ar"]), c["id"],
            L("Meet its commanders", "تعرّف على قادتها") if c["c"] else L("See this land", "شاهد هذه الأرض"))
    return s + '<div class="dots" aria-hidden="true">%s</div><a class="skip" href="#civs">%s</a></div></section>\n' % ("<i></i>" * len(civs), L("Skip", "تخطَّ"))


MOVES = {"melee": [("idle", "Stand", "وقفة"), ("strike", "Strike", "ضربة"), ("heavy", "Heavy strike", "ضربة قوية"), ("guard", "Guard", "صدّ"), ("victory", "Victory", "نصر")],
         "bow": [("idle", "Stand", "وقفة"), ("walk", "Walk", "مشي")]}
with open(os.path.join(ROOT, "..", "tools", "website_3d.json"), encoding="utf-8") as _f:
    HANDS = json.load(_f)


def turn3d(c, m):
    """The commander in 3D (tools/website_3d.py packs the file). It loads only after a tap."""
    mb = os.path.getsize(os.path.join(ROOT, "3d/%s.glb" % m["id"])) / 1e6 + 0.3
    return ('<section class="sec turn3d" data-glb="3d/%s.glb" data-name="%s"><h2>%s</h2><div class="stage3d" style="--land:url(img/civ/city_%s.jpg)">'
            '<img src="3d/%s.webp" alt="" loading="lazy" width="900" height="900"><button type="button" class="btn go3d">%s<small>%s</small></button>'
            '<div class="bar3d" role="status" aria-label="Loading"><i></i></div><p class="bad3d">%s</p><p class="hint3d">%s</p></div><div class="moves3d">%s</div></section>\n') % (
        m["id"], html.escape(m["en"]), L("Up close in 3D", "عن قرب بالأبعاد الثلاثة"), c["id"], m["id"],
        L("See in 3D", "شاهد المجسم"), L("About %.0f MB" % mb, "نحو %.0f ميغابايت" % mb),
        L("It did not load. Check your connection and try again.", "لم يكتمل التحميل. تحقق من اتصالك وحاول مرة أخرى."),
        L("Drag to turn, pinch to come closer", "اسحب لتدير المجسم، وقرّب بإصبعين"),
        "".join('<button type="button" data-move="%s" aria-pressed="%s">%s</button>' % (k, "true" if k == "idle" else "false", L(a, b)) for k, a, b in MOVES[HANDS[m["id"]]["style"]]))


def civ_window(c):
    men = ""
    for m in c["c"]:
        rows = "<dt>%s</dt><dd>%s</dd>" % (L("Weapon", "السلاح"), L(m["w_en"], m["w_ar"]))
        if m.get("u"):
            rows += "<dt>%s</dt><dd>%s</dd>" % (L("Ultimate", "الضربة الخاصة"), L(m["u"], m["u_ar"]))
        men += ('<article class="cmd"><a class="go-page" href="%s"><img src="img/civ/c_%s.jpg" alt="" loading="lazy" width="432" height="768"></a><div><h3><a href="%s">%s</a></h3>%s<dl>%s</dl>%s</div></article>') % (
            page_of(m), m["id"], page_of(m), L(m["en"], m["ar"]), '<p class="t">%s</p>' % L(m["t_en"], m["t_ar"]) if m.get("t_en") else "", rows,
            "<p>%s</p>" % L(m["s_en"], m["s_ar"]) if m.get("s_en") else "")
    if not men:
        men = '<p class="none">%s</p>' % L("Its legendary commanders are still on their way. Until they arrive, its classic heroes lead the army.",
                                         "قادتها الأسطوريون لم يصلوا بعد. وحتى يصلوا يقود جيشها الأبطال الكلاسيكيون.")
    return ('<dialog class="civ-win" id="civ-%s" aria-label="%s"><button type="button" class="x" aria-label="Close">&times;</button>'
            '<div class="land"><img src="img/civ/city_%s.jpg" alt="" loading="lazy" width="768" height="384"><div><h2>%s</h2><p>%s</p></div></div>'
            '<div class="cmds">%s</div></dialog>') % (c["id"], c["en"], c["id"], L(c["en"], c["ar"]), L(c["d_en"], c["d_ar"]), men)


def update_card(u, latest=False):
    items_en = "".join("<li>%s</li>" % html.escape(i) for i in u["en"])
    items_ar = "".join("<li>%s</li>" % html.escape(i) for i in u["ar"])
    tag = ('<span class="tag">%s</span>' % L("NEW", "جديد")) if latest else ""
    return ('<article class="card doc upd"><h2>%s%s</h2><p class="when">%s · %s</p>%s</article>') % (
        L(html.escape(u["title_en"]), html.escape(u["title_ar"])), tag,
        html.escape(u["version"]), html.escape(u["date"]),
        L("<ul>%s</ul>" % items_en, "<ul>%s</ul>" % items_ar, "div"))


# "Which commander are you?": each answer and each commander is a point of five traits:
# courage, cunning, mercy, patience, precision. The nearest direction wins (fun.js does the same sum).
QUIZ = [
    ("An army twice your size marches towards you. What do you do?", "جيش ضعف جيشك يتقدم نحوك. ماذا تفعل؟", [
        ("Strike first, before it is ready", "أضرب أولًا قبل أن يستعد", [2, 0, 0, 0, 1]), ("Draw it into a trap", "أستدرجه إلى كمين", [0, 3, 0, 0, 0]),
        ("Fall back until it is tired", "أنسحب حتى يتعب", [0, 1, 0, 3, 0]), ("Offer its general a fair peace", "أعرض على قائده صلحًا عادلًا", [0, 0, 3, 0, 0])]),
    ("You may take one thing into battle.", "لك أن تأخذ شيئًا واحدًا إلى المعركة.", [
        ("A sword and a shield", "سيف ودرع", [1, 0, 1, 1, 0]), ("A bow that never misses", "قوس لا يخطئ", [0, 0, 0, 0, 3]),
        ("The heaviest weapon there is", "أثقل سلاح موجود", [3, 0, 0, 0, 0]), ("A map and a good plan", "خريطة وخطة محكمة", [0, 3, 0, 0, 0])]),
    ("You won. What is your first order?", "انتصرت. ما أول أمر تصدره؟", [
        ("Free the prisoners", "أطلقوا سراح الأسرى", [0, 0, 3, 0, 0]), ("Chase them to the end", "طاردوهم حتى النهاية", [2, 0, 0, 0, 1]),
        ("Build forts on the border", "ابنوا الحصون على الحدود", [0, 1, 0, 2, 0]), ("Write down what we learned", "اكتبوا ما تعلمناه", [0, 1, 1, 0, 1])]),
    ("What do your soldiers say about you?", "ماذا يقول عنك جنودك؟", [
        ("Nothing scares our commander", "قائدنا لا يخاف شيئًا", [3, 0, 0, 0, 0]), ("Always three steps ahead", "يسبق العدو بثلاث خطوات", [0, 3, 0, 0, 0]),
        ("Falls seven times, rises eight", "يسقط سبعًا وينهض ثمانيًا", [0, 0, 0, 3, 0]), ("No detail escapes those eyes", "لا يفوته أي تفصيل", [0, 0, 0, 0, 3])]),
    ("Where do you stand in the battle?", "أين تقف في المعركة؟", [
        ("In the very first line", "في الصف الأول", [3, 0, 0, 0, 0]), ("On the hill, seeing everything", "على التل أرى كل شيء", [0, 2, 0, 0, 1]),
        ("Beside the weakest soldier", "بجانب أضعف جندي", [0, 0, 3, 0, 0]), ("At the gate no one may pass", "عند البوابة التي لا يعبرها أحد", [0, 0, 0, 3, 0])]),
]
TRAITS = {
    "saladin": [1, 1, 4, 1, 0], "baybars": [3, 3, 0, 0, 0], "antarah_ibn_shaddad": [3, 0, 2, 0, 2], "gorgo": [1, 3, 0, 0, 2], "philip_ii": [1, 3, 0, 2, 0],
    "arslan": [2, 0, 2, 2, 0], "tarkhan_attila": [3, 0, 0, 1, 1], "thutmose_iii": [3, 2, 0, 0, 2], "robert_bruce": [2, 0, 1, 3, 0], "master_wenwu": [0, 3, 2, 1, 0],
    "kazenori": [2, 0, 0, 1, 3], "eulji_mundeok": [0, 2, 1, 3, 0], "gang_gamchan": [0, 2, 0, 3, 1], "sejong": [0, 2, 2, 0, 2], "yi_seong_gye": [0, 1, 2, 1, 3]}


def result_page(c, m):
    """The result somebody shares: its own small page, so that the link shows that commander's picture."""
    page = "quiz/%s.html" % m["id"].replace("_", "-")
    s = head("I am %s. Which commander are you?" % m["en"], "أنا %s. أي قائد أنت؟" % m["ar"], "Five questions, and you know which commander of Crown 96 you are.",
             "quiz", url=page, image="img/commander/%s.jpg" % m["id"], up="../")
    s += ('<main class="quiz">\n<article class="card doc result"><small>%s</small><h1>%s</h1><img src="img/commander/%s_card.jpg" alt="%s" width="540" height="960"><p class="story">%s</p>'
          '<div class="acts"><a class="btn" href="quiz.html">%s</a><a class="btn plain" href="%s">%s</a></div></article>\n</main>\n') % (
        L("Your friend is", "صديقك هو"), L(m["en"], m["ar"]), m["id"], html.escape(m["en"]), L(m["s_en"], m["s_ar"]),
        L("And you? Find out", "وأنت؟ اكتشف"), page_of(m), L("Meet this commander", "تعرّف على هذا القائد"))
    write(page, s + FOOT)


def fun_pages(men):
    """quiz.html, its results, and compare.html. fun.js runs both from the data printed here."""
    data = [{"id": m["id"], "slug": m["id"].replace("_", "-"), "en": m["en"], "ar": m["ar"], "t": [m.get("t_en", ""), m.get("t_ar", "")], "c": [c["en"], c["ar"]], "ci": c["id"],
             "w": [m["w_en"], m["w_ar"]], "u": [m.get("u", ""), m.get("u_ar", "")], "s": [m.get("s_en", ""), m.get("s_ar", "")], "far": "Bow" in m["w_en"], "v": TRAITS.get(m["id"])} for c, m in men]
    blob = '<script type="application/json" id="men">%s</script>\n<script src="fun.js" defer></script>\n</body>' % json.dumps(data, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    s = head("Which Crown 96 commander are you?", "أي قائد في Crown 96 أنت؟", "Five questions, and you know which of the legendary commanders you are.", "quiz")
    s += '<main class="quiz">\n<article class="card doc" id="ask"><h1>%s</h1><p class="lead">%s</p><div class="steps" aria-hidden="true">%s</div>' % (
        L("Which commander are you?", "أي قائد أنت؟"), L("Five questions, one answer each.", "خمسة أسئلة، وإجابة واحدة لكل سؤال."), "<i></i>" * len(QUIZ))
    for n, (en, ar, answers) in enumerate(QUIZ):
        s += '<fieldset%s><legend>%s</legend>%s</fieldset>' % ("" if n == 0 else " hidden", L(en, ar), "".join(
            '<button type="button" data-v="%s">%s</button>' % (",".join(map(str, v)), L(a, b)) for a, b, v in answers))
    s += '<button type="button" class="text back" hidden>%s</button></article>\n<article class="card doc result" id="result" hidden aria-live="polite"></article>\n</main>\n' % L("Back", "السؤال السابق")
    write("quiz.html", s + FOOT.replace("</body>", blob))
    s = head("Compare two commanders | Crown 96", "قارن بين قائدين | Crown 96", "Put two commanders of Crown 96 face to face: civilization, weapon, reach and ultimate.", "compare")
    opts = "".join('<option value="%s" data-en="%s" data-ar="%s">%s</option>' % (m["id"].replace("_", "-"), html.escape(m["en"]), m["ar"], html.escape(m["en"])) for _, m in men)
    s += ('<main class="wide versus">\n<h1>%s</h1><p class="lead">%s</p>\n<section class="duel"><div class="side" data-side="0"><select aria-label="First commander">%s</select><a><img alt="" width="540" height="960"></a></div>'
          '<b class="vs" aria-hidden="true">VS</b><div class="side" data-side="1"><select aria-label="Second commander">%s</select><a><img alt="" width="540" height="960"></a></div></section>\n'
          '<div class="faceoff" aria-live="polite"></div>\n<div class="acts">%s</div>\n</main>\n') % (
        L("Face to face", "وجهًا لوجه"), L("Choose two commanders and compare them.", "اختر قائدين وقارن بينهما."), opts, opts, SHARE)
    write("compare.html", s + FOOT.replace("</body>", blob.replace("<script src=", '<script src="film.js" defer></script>\n<script src=')))
    os.makedirs(os.path.join(ROOT, "quiz"), exist_ok=True)
    for c, m in men:
        if m["id"] in TRAITS:
            result_page(c, m)


def lost_page():
    """404.html: GitHub Pages shows it for any address that does not exist, at any depth, hence the base "/"."""
    s = head("Off the map | Crown 96", "خارج الخريطة | Crown 96", "This page does not exist.", "lost", url="404.html", up="/").replace('<link rel="canonical"', '<meta name="robots" content="noindex">\n<link rel="canonical"')
    s += ('<main class="wide lost">\n<section><img src="img/civ/man_arabia.webp" alt="" width="432" height="768"><div><h1>%s</h1><p>%s</p>'
          '<div class="acts"><a class="btn" href="./">%s</a><a class="btn plain" href="events.html">%s</a></div></div></section>\n</main>\n') % (
        L("You rode off the map", "خرجت عن الخريطة"), L("Our scout searched the whole desert, and this page is not here. The link may be old or mistyped.",
          "فتّش كشّافنا الصحراء كلها ولم يجد هذه الصفحة. ربما الرابط قديم أو فيه خطأ."), L("Back to the city", "العودة إلى المدينة"), L("See the events", "شاهد الأحداث"))
    write("404.html", s + FOOT)


GAME = {"@context": "https://schema.org", "@type": "VideoGame", "name": "Crown 96: War of Civilizations", "alternateName": "Crown 96", "url": SITE,
        "image": SITE + "img/hero_wide.jpg", "description": "Lead a great civilization, command its legendary leaders in real-time duels and climb the online Arena.",
        "genre": ["Action", "Fighting", "Role-playing"], "gamePlatform": ["Android", "iOS"], "operatingSystem": "Android, iOS", "applicationCategory": "GameApplication",
        "playMode": ["SinglePlayer", "MultiPlayer"], "inLanguage": "en", "isAccessibleForFree": True, "publisher": {"@type": "Organization", "name": "Crown 96", "url": SITE}}


def main():
    with open(os.path.join(ROOT, "updates.json"), encoding="utf-8") as f:
        ups = [u for u in json.load(f) if u.get("published")]

    civs = json.load(open(os.path.join(ROOT, "civs.json"), encoding="utf-8"))

    # ---------- home
    s = head("Crown 96: War of Civilizations", "Crown 96: حرب الحضارات",
             "Lead a great civilization, command its legendary leaders in real-time duels and climb the online Arena.", "home")
    s = s.replace("</head>", '<script type="application/ld+json">%s</script>\n</head>' % json.dumps(GAME))
    s += '''<main class="wide home">
<section class="hero big"><div class="pic"><picture><source media="(max-width: 640px)" srcset="img/hero_phone.jpg" width="900" height="900"><img src="img/hero_wide.jpg" alt="Baybars, commander of Arabia, before his desert city" width="1920" height="1080" fetchpriority="high"></picture>%s<i class="embers" aria-hidden="true"></i></div><div class="in"><h1>%s</h1><p>%s</p>%s<span class="note-soon">%s</span></div></section>
''' % (
        film("hero", "hero-film").replace(" loop", ' data-phone="img/film/hero_phone.mp4"' if has("img/film/hero_phone.mp4") else "").replace(' poster="img/film/hero.jpg"', "") if has("img/film/hero.mp4") else "",
        L("Forge your legend", "اصنع أسطورتك"),
        L("Choose a civilization, take command of its legendary leaders and win real-time duels across endless stages. Then prove yourself against real players in the online Arena.",
          "اختر حضارتك وقُد أبطالها الأسطوريين، وانتصر في مبارزات مباشرة عبر مراحل لا تنتهي. ثم أثبت نفسك أمام لاعبين حقيقيين في الساحة أونلاين."),
        stores(), L("Free to play. Google Play first, then the App Store.", "مجانية. على Google Play أولاً ثم App Store."))
    s += '<a class="nextev" id="nextev" href="events.html" hidden><div><small></small><h2>%s</h2></div><p class="left"></p></a>\n' % "".join(
        '<span data-name="%s" hidden>%s</span>' % (e[0], L(e[1], e[2])) for e in EVENTS)
    s += '<section class="sec"><h2>%s</h2><p class="lead">%s</p><div class="grid slide">%s</div></section>\n' % (
        L("A war of civilizations", "حرب الحضارات"),
        L("Each civilization has its own commanders, weapons, story and living homeland.",
          "لكل حضارة قادتها وأسلحتها وقصتها وأرضها الحية."),
        feat("strike3d", "Real-time duels", "مبارزات مباشرة",
             "Strike, guard, jump and unleash your commander's skills. Every fight is won by skill.",
             "اضرب، صُدّ، اقفز وأطلق مهارات قائدك. كل معركة تُكسب بالمهارة.")
        + feat("arena3d", "Online Arena", "الساحة أونلاين",
               "Duel real players, climb the ranks from Bronze upward and win prizes in a new Competition every six days.",
               "بارز لاعبين حقيقيين، اصعد في الرتب من البرونز، واربح الجوائز في منافسة جديدة كل ستة أيام.")
        + feat("ult3d", "Legendary commanders", "قادة أسطوريون",
               "Level up your commander, earn stars, equip gear and pick the skills you take into battle.",
               "طوّر قائدك، اجمع النجوم، جهّزه بالعتاد واختر المهارات التي يأخذها إلى المعركة.")
        + feat("boss3d", "Weekend events", "أحداث نهاية الأسبوع",
               "World Boss, Civilization War, the Lucky Wheel and more, with new prizes every week.",
               "الزعيم العالمي، حرب الحضارات، عجلة الحظ وغيرها، مع جوائز جديدة كل أسبوع."))
    s += journey(civs)
    s += '<section class="sec" id="civs"><h2>%s</h2><p class="lead">%s</p><div class="civs">%s</div></section>\n' % (
        L("Choose your civilization", "اختر حضارتك"),
        L("Every thirty map stages a new civilization's story begins. Arabia comes first.",
          "كل ثلاثين مرحلة في الخريطة تبدأ قصة حضارة جديدة، والبداية مع العرب.")
        + " " + L("Tap a card to meet its commanders.", "اضغط على البطاقة لتتعرف على قادتها."),
        "".join(civ_card(c) for c in civs))
    s += "".join(civ_window(c) for c in civs) + "\n"
    s += ('<section class="sec twins"><a class="twin" href="quiz.html"><span class="men3">%s</span><h2>%s</h2><p>%s</p></a>'
          '<a class="twin" href="compare.html"><span class="men2"><img src="3d/saladin.webp" alt="" loading="lazy" width="900" height="900"><b>VS</b><img src="3d/gorgo.webp" alt="" loading="lazy" width="900" height="900"></span><h2>%s</h2><p>%s</p></a></section>\n') % (
        "".join('<img src="3d/%s.webp" alt="" loading="lazy" width="900" height="900">' % i for i in ("sejong", "robert_bruce", "thutmose_iii")),
        L("Which commander are you?", "أي قائد أنت؟"), L("Five questions, and you will know.", "خمسة أسئلة وتعرف الجواب."),
        L("Face to face", "وجهًا لوجه"), L("Compare any two commanders.", "قارن بين أي قائدين."))
    s += '<section class="sec"><h2>%s</h2><div class="shots">%s</div></section>\n' % (
        L("From the game", "من داخل اللعبة"),
        "".join('<a href="img/%s.jpg" data-pswp-width="1200" data-pswp-height="675" target="_blank"><img src="img/%s_s.jpg" alt="%s" loading="lazy" width="600" height="338"></a>' % (i, i, a)
                for i, a in [("duel3d", "Duel"), ("team3d", "Team battle"), ("strike3d", "World Boss"), ("lobby3d", "Saladin in the lobby")]))
    if ups:
        s += '<section class="sec"><h2>%s</h2>%s<p class="small"><a href="updates.html">%s</a></p></section>\n' % (
            L("Latest update", "آخر تحديث"), update_card(ups[0], True), L("All updates", "كل التحديثات"))
    s += '<section class="sec band"><h2>%s</h2><p>%s</p>%s</section>\n</main>\n' % (
        L("Ready for battle?", "هل أنت مستعد للمعركة؟"),
        L("New updates arrive every Wednesday.", "تصل التحديثات الجديدة كل يوم أربعاء."), stores(True))
    s += FOOT.replace("</body>", '<script src="events.js" defer></script>\n<script src="film.js" defer></script>\n</body>')
    write("index.html", s)

    # ---------- download
    s = head("Download Crown 96", "تنزيل Crown 96", "Download Crown 96 for Android and iPhone.", "download")
    s += '<main>\n<article class="card doc"><h1>%s</h1><p class="lead">%s</p>%s' % (
        L("Download Crown 96", "تنزيل Crown 96"),
        L("Free to play on phones and tablets.", "مجانية على الجوالات والأجهزة اللوحية."), stores(True))
    s += '<p class="small">%s</p>' % L("The store buttons open as soon as the game is live in each store.",
                                       "تعمل أزرار المتاجر فور نزول اللعبة في كل متجر.")
    s += "<h2>%s</h2>%s" % (L("What you need", "ما تحتاجه"), L(
        "<ul class='req'><li>An Android phone or tablet, or an iPhone or iPad</li><li>Internet for the Arena, chat and events</li><li>A Crown 96 account, Google or Apple to keep your progress safe</li></ul>",
        "<ul class='req'><li>جوال أو جهاز لوحي بنظام أندرويد، أو آيفون أو آيباد</li><li>إنترنت للساحة والدردشة والأحداث</li><li>حساب Crown 96 أو Google أو Apple لحفظ تقدمك</li></ul>", "div"))
    s += "<h2>%s</h2>%s" % (L("Updates", "التحديثات"), L(
        "<p>The game updates through your store every Wednesday. See what changed on the <a href='updates.html'>updates page</a>.</p>",
        "<p>تتحدث اللعبة عبر المتجر كل يوم أربعاء. شاهد ما تغيّر في <a href='updates.html'>صفحة التحديثات</a>.</p>", "div"))
    s += "<h2>%s</h2>%s" % (L("Your account", "حسابك"), L(
        "<p>Create or manage your account on the <a href='account.html'>account page</a>. The same account signs you in inside the game.</p>",
        "<p>أنشئ حسابك أو أدِره في <a href='account.html'>صفحة الحساب</a>. نفس الحساب يدخلك إلى اللعبة.</p>", "div"))
    s += "</article>\n</main>\n" + FOOT
    write("download.html", s)

    # ---------- events
    s = head("Crown 96 events", "أحداث Crown 96", "World Boss, Civilization War, Lucky Wheel and Archery Range: what runs in Crown 96 this week and when it opens.", "events")
    s += ('<main class="wide evs">\n<h1>%s</h1><p class="lead">%s</p><ul class="week" id="evweek"></ul>\n<div id="evlist">%s</div>\n'
          '<article class="ev comp" data-ev="comp"><div><span class="state"></span><h2>%s</h2><p class="left"></p><p>%s</p><p class="when"></p><a class="btn" href="champions.html">%s</a></div></article>\n</main>\n') % (
        L("Events", "الأحداث"), L("Times are shown in your own time zone.", "الأوقات معروضة بتوقيت جهازك."),
        "".join(event_card(e, civs) for e in EVENTS), L("Arena Competition", "منافسة الساحة"),
        L("A new competition every six days. Win online duels to climb its table.", "منافسة جديدة كل ستة أيام. اكسب المبارزات أونلاين لتصعد في جدولها."),
        L("See the champions", "شاهد الأبطال"))
    s += FOOT.replace("</body>", '<script src="events.js" defer></script>\n</body>')
    write("events.html", s)

    # ---------- champions: the running competition's table, read live from the Arena server
    with open(os.path.join(ROOT, "shop.json"), encoding="utf-8") as f:
        server = json.load(f)["checkout"]
    s = head("Crown 96 Arena champions", "أبطال ساحة Crown 96", "The best players of the running Crown 96 Arena competition.", "champions")
    s += ('<main class="evs">\n<h1>%s</h1><p class="lead">%s</p><div class="ev comp" data-ev="comp"><div><h2>%s</h2><p class="left"></p></div></div>\n'
          '<p class="note" id="champs_note" hidden></p><ol class="champs" id="champs" data-from="%s/arena/top"></ol>\n</main>\n') % (
        L("Arena champions", "أبطال الساحة"), L("The top twenty of the running competition.", "أفضل عشرين لاعبًا في المنافسة الحالية."),
        L("This competition", "هذه المنافسة"), server)
    s += FOOT.replace("</body>", '<script src="events.js" defer></script>\n<script src="champions.js" defer></script>\n</body>')
    write("champions.html", s)

    # ---------- a page for each commander
    os.makedirs(os.path.join(ROOT, "commanders"), exist_ok=True)
    men = [(c, m) for c in civs for m in c["c"]]
    for n, (c, m) in enumerate(men):
        mates = [o for o in c["c"] if o is not m]
        rest = [men[(n + k) % len(men)][1] for k in range(1, len(men)) if men[(n + k) % len(men)][0] is not c]
        commander_page(c, m, (mates + rest)[:5])

    fun_pages(men)
    lost_page()

    # ---------- for search engines
    urls = ["", "events.html", "quiz.html", "compare.html", "champions.html", "updates.html", "shop.html", "download.html", "support.html", "terms.html", "privacy.html"] + [page_of(m) for _, m in men]
    write("sitemap.xml", '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n%s</urlset>\n'
          % "".join("<url><loc>%s%s</loc></url>\n" % (SITE, u) for u in urls))
    write("robots.txt", "User-agent: *\nDisallow: /studio/\nDisallow: /admin.html\nSitemap: %ssitemap.xml\n" % SITE)

    # ---------- updates
    s = head("Crown 96 updates", "تحديثات Crown 96", "What is new in every Crown 96 update.", "updates")
    s += '<main>\n<h1>%s</h1><p class="lead">%s</p>\n' % (
        L("Latest updates", "آخر التحديثات"), L("A new update every Wednesday.", "تحديث جديد كل يوم أربعاء."))
    s += "\n".join(update_card(u, i == 0) for i, u in enumerate(ups)) or '<p class="lead">%s</p>' % L("No updates yet.", "لا توجد تحديثات بعد.")
    s += "\n</main>\n" + FOOT
    write("updates.html", s)

    # ---------- shop: the packs come from shop.json and are drawn by shop.js
    s = head("Crown 96 web shop", "متجر Crown 96",
             "Official Crown 96 web shop: gem packs with extra gems, delivered to your game account.", "shop")
    s += SHOP_BODY + FOOT.replace("</body>", '<script src="fb.js" defer></script>\n<script src="shop.js" defer></script>\n</body>')
    write("shop.html", s)

    # ---------- support: ticket form + the visitor's tickets (support.js, Firestore tickets/)
    s = head("Crown 96 help and support", "مساعدة ودعم Crown 96", "Ask the Crown 96 team for help: account, purchases, bugs and ideas.", "support")
    s += SUPPORT_BODY + FOOT.replace("</body>", '<script src="fb.js" defer></script>\n<script src="support.js" defer></script>\n</body>')
    write("support.html", s)


# the shop page's body, English and Arabic together (shop.js fills the offers from shop.json)
SHOP_BODY = '''<main class="wide">
<section class="shop-top">
  <div class="shop-game"><img src="img/icon192.png?v=2" alt="" width="72" height="72">
    <div><h1>Crown 96</h1><span class="chip">GLOBAL</span><span class="chip off"><span class="l-en">Official</span><span class="l-ar" hidden>رسمي</span></span></div></div>
  <div class="signbar" id="signbar">
    <span id="sign_out_txt"><span class="l-en">Sign in with your game account</span><span class="l-ar" hidden>سجّل الدخول بحساب اللعبة</span></span>
    <a class="btn" id="sign_btn" href="account.html?next=shop.html"><span class="l-en">Sign in</span><span class="l-ar" hidden>دخول</span></a>
    <span id="sign_in_txt" hidden></span>
  </div>
</section>
<section class="gift" id="gift" hidden></section>
<section class="deal" id="deal" hidden></section>
<section class="season" id="season" hidden></section>
<div class="shop-tabs" role="tablist">
  <button type="button" role="tab" data-tab="daily" aria-selected="true"><span class="l-en">Daily</span><span class="l-ar" hidden>العروض اليومية</span></button>
  <button type="button" role="tab" data-tab="supply" aria-selected="false"><span class="l-en">Supplies</span><span class="l-ar" hidden>الإمدادات</span></button>
  <button type="button" role="tab" data-tab="gems" aria-selected="false"><span class="l-en">Gem packs</span><span class="l-ar" hidden>حزم الجواهر</span></button>
</div>
<div class="tab-note" id="tab_note" hidden><p id="tab_txt"></p></div>
<div class="packs" id="packs"></div>
<section class="featured" id="featured" hidden><div><p id="feat_txt"></p><small><span class="l-en">Purchases are added to the account you are signed in with.</span><span class="l-ar" hidden>تُضاف المشتريات إلى الحساب الذي سجلت الدخول به.</span></small></div><img id="feat_img" alt=""></section>
<p class="small"><span class="l-en">Prices in US dollars. Purchases arrive in your game mail within a few minutes of payment. See the <a href='terms.html'>Terms</a>.</span><span class="l-ar" hidden>الأسعار بالدولار الأمريكي. تصل المشتريات إلى بريد اللعبة خلال دقائق من الدفع. راجع <a href='terms.html'>الشروط</a>.</span></p>
</main>
<div class="sheet-bg" id="sheet" hidden></div>
'''


SUPPORT_BODY = '''<main>
<article class="card doc">
<h1>%s</h1>
<p class="lead">%s</p>
<form id="tform" novalidate>
  <label for="t_cat">%s</label>
  <select id="t_cat">
    <option value="account">%s</option><option value="purchase">%s</option><option value="bug">%s</option>
    <option value="idea">%s</option><option value="other">%s</option>
  </select>
  <label for="t_email">%s</label>
  <input id="t_email" type="email" autocomplete="email" maxlength="120">
  <label for="t_subject">%s</label>
  <input id="t_subject" type="text" maxlength="120">
  <label for="t_body">%s</label>
  <textarea id="t_body" maxlength="3000"></textarea>
  <button class="btn" id="t_send" type="submit">%s</button>
  <p class="note" id="t_note" aria-live="polite"></p>
</form>
</article>
<article class="card doc" id="mine" hidden>
<h2>%s</h2>
<div id="tlist"></div>
</article>
</main>
''' % (L("Help and support", "المساعدة والدعم"),
       L("Write to the Crown 96 team. We answer here on this page, usually within two days.", "راسل فريق Crown 96. نرد عليك هنا في هذه الصفحة، عادةً خلال يومين."),
       L("What is it about?", "عن ماذا تريد أن تسأل؟"),
       "%s" % "Account / الحساب", "Purchase / الشراء", "Bug / خلل في اللعبة", "Idea / اقتراح", "Other / أخرى",
       L("Your email (so we can also reach you)", "بريدك الإلكتروني (لنتواصل معك أيضاً)"),
       L("Subject", "الموضوع"), L("Message", "الرسالة"), L("SEND", "إرسال"), L("Your tickets", "تذاكرك"))


with open(os.path.join(ROOT, "..", "tools", "website_light.json"), encoding="utf-8") as _f:
    TINY = json.load(_f)
PIC = re.compile(r"img/([\w/]+)\.(?:jpg|png)")


def light(text):
    """The page's pictures as .webp (tools/website_light.py makes them), with a tiny blurred preview behind
    each until it has loaded. The <head> keeps .jpg: chat apps need it for the picture of a shared link."""
    top, cut, body = text.partition("</head>")
    small = body.find("<dialog") if "<dialog" in body else len(body)  # no previews in windows that open later

    def preview(m):
        key = re.search(r' src="img/([\w/]+)\.', m[0])
        key = key and ("hero_phone" if key[1] == "hero_wide" else key[1][:-2] if key[1].endswith("_s") else key[1])
        return m[0] if m.start() > small or key not in TINY else '<img style="background:url(%s) center/cover"%s' % (TINY[key], m[0][4:])

    body = re.sub(r"<img [^>]*>", preview, body)
    body = PIC.sub(lambda m: "img/%s.webp" % m[1] if has("img/%s.webp" % m[1]) else m[0], body)
    return top + cut + body


def write(name, text):
    text = light(text)
    with open(os.path.join(ROOT, name), "w", encoding="utf-8") as f:
        f.write(text)
    print("wrote", name)


if __name__ == "__main__":
    main()
