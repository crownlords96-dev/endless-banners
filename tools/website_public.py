"""Writes the public Crown 96 website pages: website/index.html, download.html, updates.html.

Change the words here, then run:  python3 -I tools/website_public.py
Update notes live in website/updates.json (newest first); this script turns them into
updates.html and shows the newest one on the home page. Every text has English + Arabic.
"""
import html
import json
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "website")
CUR = ' aria-current="page"'


def L(en, ar, tag="span"):
    return '<%s class="l-en">%s</%s><%s class="l-ar" hidden>%s</%s>' % (tag, en, tag, tag, ar, tag)


def head(title, title_ar, desc, page):
    c = {p: (CUR if p == page else "") for p in ("home", "updates", "download", "shop", "support")}
    return '''<!DOCTYPE html>
<html lang="en" dir="ltr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title data-ar="%(tar)s">%(t)s</title>
<meta name="description" content="%(d)s">
<meta property="og:title" content="%(t)s">
<meta property="og:description" content="%(d)s">
<meta property="og:image" content="https://crownbot.app/img/hero_wide.jpg">
<meta name="theme-color" content="#17100b">
<link rel="icon" href="favicon.png?v=2">
<link rel="apple-touch-icon" href="apple-touch-icon.png">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Alegreya+Sans:wght@500;700&family=Cinzel:wght@700&family=Noto+Kufi+Arabic:wght@500;700&display=swap" rel="stylesheet">
<link rel="stylesheet" href="site.css">
<script src="site.js" defer></script>
<script src="motion.js" defer></script>
</head>
<body>
<header class="top">
  <a class="brand" href="./">CROWN 96<small>%(tag)s</small></a>
  <nav class="links" aria-label="Site">
    <a href="./"%(h)s>%(n_h)s</a>
    <a href="updates.html"%(u)s>%(n_u)s</a>
    <a href="shop.html"%(sh)s>%(n_s)s</a>
    <a href="account.html">%(n_a)s</a>
    <a class="cta" href="download.html"%(dl)s>%(n_d)s</a>
    <button class="lang" id="lang" type="button">العربية</button>
  </nav>
</header>
''' % dict(t=html.escape(title), tar=html.escape(title_ar), d=html.escape(desc),
           tag=L("WAR OF CIVILIZATIONS", "حرب الحضارات"),
           h=c["home"], u=c["updates"], dl=c["download"], sh=c["shop"], n_s=L("Shop", "المتجر"),
           n_h=L("Home", "الرئيسية"), n_u=L("Updates", "التحديثات"),
           n_a=L("Account", "الحساب"), n_d=L("Download", "تنزيل"))


FOOT = '''<footer>
  <nav aria-label="More">
    <a href="download.html">%s</a>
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
''' % (L("Download", "تنزيل"), L("Updates", "التحديثات"), L("Shop", "المتجر"), L("Account", "الحساب"),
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
    return ('<article class="feat"><img src="img/%s_s.jpg" srcset="img/%s_s.jpg 600w, img/%s.jpg 1200w" '
            'sizes="(max-width: 640px) 100vw, 360px" alt="" loading="lazy" width="600" height="338">'
            '<div><h3>%s</h3><p>%s</p></div></article>') % (img, img, img, L(h_en, h_ar), L(p_en, p_ar))


def civ_card(c):
    """A civilization: its card opens a window with its land and its commanders (civs.json;
    the pictures come from tools/website_art.py)."""
    return ('<button type="button" class="civ" data-civ="%s"><img src="img/civ/card_%s.jpg" alt="" loading="lazy" width="432" height="768">'
            '<b>%s</b></button>') % (c["id"], c["id"], L(c["en"], c["ar"]))


def civ_window(c):
    men = ""
    for m in c["c"]:
        rows = "<dt>%s</dt><dd>%s</dd>" % (L("Weapon", "السلاح"), L(m["w_en"], m["w_ar"]))
        if m.get("u"):
            rows += "<dt>%s</dt><dd>%s</dd>" % (L("Ultimate", "الضربة الخاصة"), L(m["u"], m["u_ar"]))
        men += ('<article class="cmd"><img src="img/civ/c_%s.jpg" alt="" loading="lazy" width="432" height="768"><div><h3>%s</h3>%s<dl>%s</dl>%s</div></article>') % (
            m["id"], L(m["en"], m["ar"]), '<p class="t">%s</p>' % L(m["t_en"], m["t_ar"]) if m.get("t_en") else "", rows,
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


def main():
    with open(os.path.join(ROOT, "updates.json"), encoding="utf-8") as f:
        ups = [u for u in json.load(f) if u.get("published")]

    civs = json.load(open(os.path.join(ROOT, "civs.json"), encoding="utf-8"))

    # ---------- home
    s = head("Crown 96: War of Civilizations", "Crown 96: حرب الحضارات",
             "Lead a great civilization, command its legendary leaders in real-time duels and climb the online Arena.", "home")
    s += '''<main class="wide home">
<section class="hero big"><div class="pic"><picture><source media="(max-width: 640px)" srcset="img/hero_phone.jpg" width="900" height="900"><img src="img/hero_wide.jpg" alt="Baybars, commander of Arabia, before his desert city" width="1920" height="1080" fetchpriority="high"></picture><i class="embers" aria-hidden="true"></i></div><div class="in"><h1>%s</h1><p>%s</p>%s<span class="note-soon">%s</span></div></section>
''' % (
        L("Forge your legend", "اصنع أسطورتك"),
        L("Choose a civilization, take command of its legendary leaders and win real-time duels across endless stages. Then prove yourself against real players in the online Arena.",
          "اختر حضارتك وقُد أبطالها الأسطوريين، وانتصر في مبارزات مباشرة عبر مراحل لا تنتهي. ثم أثبت نفسك أمام لاعبين حقيقيين في الساحة أونلاين."),
        stores(), L("Free to play. Google Play first, then the App Store.", "مجانية. على Google Play أولاً ثم App Store."))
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
    s += '<section class="sec"><h2>%s</h2><p class="lead">%s</p><div class="civs">%s</div></section>\n' % (
        L("Choose your civilization", "اختر حضارتك"),
        L("Every thirty map stages a new civilization's story begins. Arabia comes first.",
          "كل ثلاثين مرحلة في الخريطة تبدأ قصة حضارة جديدة، والبداية مع العرب.")
        + " " + L("Tap a card to meet its commanders.", "اضغط على البطاقة لتتعرف على قادتها."),
        "".join(civ_card(c) for c in civs))
    s += "".join(civ_window(c) for c in civs) + "\n"
    s += '<section class="sec"><h2>%s</h2><div class="shots">%s</div></section>\n' % (
        L("From the game", "من داخل اللعبة"),
        "".join('<a href="img/%s.jpg"><img src="img/%s_s.jpg" alt="%s" loading="lazy" width="600" height="338"></a>' % (i, i, a)
                for i, a in [("duel3d", "Duel"), ("team3d", "Team battle"), ("strike3d", "World Boss"), ("lobby3d", "Saladin in the lobby")]))
    if ups:
        s += '<section class="sec"><h2>%s</h2>%s<p class="small"><a href="updates.html">%s</a></p></section>\n' % (
            L("Latest update", "آخر تحديث"), update_card(ups[0], True), L("All updates", "كل التحديثات"))
    s += '<section class="sec band"><h2>%s</h2><p>%s</p>%s</section>\n</main>\n' % (
        L("Ready for battle?", "هل أنت مستعد للمعركة؟"),
        L("New updates arrive every Wednesday.", "تصل التحديثات الجديدة كل يوم أربعاء."), stores(True))
    s += FOOT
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
<section class="deal" id="deal" hidden></section>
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


def write(name, text):
    with open(os.path.join(ROOT, name), "w", encoding="utf-8") as f:
        f.write(text)
    print("wrote", name)


if __name__ == "__main__":
    main()
