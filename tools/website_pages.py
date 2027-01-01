"""Write the website's Terms and Privacy pages (English and Arabic on one page).

  python3 -I tools/website_pages.py

Out: website/terms.html, website/privacy.html and PRIVACY_POLICY.md (the plain copy
of the English privacy text). Change the words here, then run it again.
"""
import os, re

HEAD = '''<!DOCTYPE html>
<html lang="en" dir="ltr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<link rel="icon" href="favicon.png?v=2">
<link rel="apple-touch-icon" href="apple-touch-icon.png">
<title>%(title)s</title>
<meta name="description" content="%(desc)s">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Alegreya+Sans:wght@500;700&family=Cinzel:wght@700&family=Noto+Kufi+Arabic:wght@500;700&display=swap" rel="stylesheet">
<link rel="stylesheet" href="site.css">
</head>
<body>
<header class="top">
  <a class="brand" href="./">CROWN 96<small>WAR OF CIVILIZATIONS</small></a>
  <nav class="links" aria-label="Site">
    <a href="./"><span class="l-en">Home</span><span class="l-ar" hidden>الرئيسية</span></a>
    <a href="events.html"><span class="l-en">Events</span><span class="l-ar" hidden>الأحداث</span></a>
    <a href="updates.html"><span class="l-en">Updates</span><span class="l-ar" hidden>التحديثات</span></a>
    <a href="shop.html"><span class="l-en">Shop</span><span class="l-ar" hidden>المتجر</span></a>
    <a href="account.html"><span class="l-en">Account</span><span class="l-ar" hidden>الحساب</span></a>
    <a href="terms.html"%(c_t)s><span class="l-en">Terms</span><span class="l-ar" hidden>الشروط</span></a>
    <a href="privacy.html"%(c_p)s><span class="l-en">Privacy</span><span class="l-ar" hidden>الخصوصية</span></a>
    <button class="lang" id="lang" type="button">العربية</button>
  </nav>
</header>
<main>
<article class="card doc">
'''

FOOT = '''</article>
</main>
<footer>Crown 96</footer>
<script>
"use strict";
let lang = localStorage.getItem("c96_lang") || ((navigator.language || "").startsWith("ar") ? "ar" : "en");
function paint() {
  document.documentElement.lang = lang;
  document.documentElement.dir = lang === "ar" ? "rtl" : "ltr";
  document.querySelectorAll(".l-en").forEach((el) => { el.hidden = lang !== "en"; });
  document.querySelectorAll(".l-ar").forEach((el) => { el.hidden = lang !== "ar"; });
  document.getElementById("lang").textContent = lang === "ar" ? "English" : "العربية";
}
document.getElementById("lang").addEventListener("click", () => { lang = lang === "ar" ? "en" : "ar"; localStorage.setItem("c96_lang", lang); paint(); });
paint();
</script>
</body>
</html>
'''
CUR = ' aria-current="page"'
ACC = "<a href='account.html'>"
PRI = "<a href='privacy.html'>"

TERMS_EN = [
    ("h1", "Terms of Service"), ("lead", "Last updated: December 2026"),
    ("p", "These terms are the agreement between you and the developer of Crown 96 (&quot;the game&quot;). By installing the game, creating an account or playing, you accept them. If you do not accept them, please do not use the game."),
    ("h2", "1. Who can play"),
    ("p", "You must be at least 13 years old, and old enough for the age rating shown for the game in your app store. If you are under 18, a parent or guardian must agree to these terms for you."),
    ("h2", "2. Your account"),
    ("p", "You sign in with a Crown 96 account (email and password), Google or Apple. Keep your password to yourself: you are responsible for what happens in your account. You may sign out and sign in with another account on the same device. You can delete your account at any time in the game (Settings, Account) or on the " + ACC + "account page</a>."),
    ("h2", "3. Names and fair play"),
    ("p", "Player names use letters and numbers only and must not insult, impersonate or mislead. You agree not to cheat, use bots or modified copies of the game, exploit bugs on purpose, trade or sell accounts, or disturb other players' games. We may rename, suspend or close accounts that break these rules, and remove their scores from rankings and events."),
    ("h2", "4. Chat"),
    ("p", "Be respectful. No hate, harassment, threats, sexual content, spam or sharing of personal information. Messages can be reported by players and reviewed by us. Messages are removed automatically after about 7 days."),
    ("h2", "5. Gold, gems and items"),
    ("p", "Gold, gems, keys, commanders, stickers and other items are part of the game. They have no value in real money, cannot be exchanged for money and are licensed to you for play, not sold to you. We may change how they work, their prices and their strength to keep the game balanced."),
    ("h2", "6. Purchases and ads"),
    ("p", "Purchases are handled by your app store (Google Play or the App Store) under its own rules, including refunds. Purchases on the official web shop (crownbot.app/shop.html) are handled by our payment partner, which shows its own terms and refund rules at checkout; the items go to the account you are signed in with. We never see your card details. Ads are optional: you choose to watch one for a reward."),
    ("h2", "7. Events and prizes"),
    ("p", "Events such as World Boss and Civilization War run at set times and give in-game prizes only. Where an event gives prizes by chance, the chance of each prize is shown in the game before you take part."),
    ("h2", "8. Ownership"),
    ("p", "The game, its art, characters, music, text and code belong to the developer or are used under licence. You get a personal, non-transferable permission to play. You may share screenshots and videos of your play."),
    ("h2", "9. Changes and availability"),
    ("p", "The game is updated often and may change, pause or end. We try to keep it running, but it is provided &quot;as is&quot;, without a promise that it will always be available or free of errors. Online features need an internet connection."),
    ("h2", "10. Responsibility"),
    ("p", "As far as the law allows, the developer is not liable for indirect losses, lost progress caused by events outside our control, or problems caused by your device or connection. Nothing here removes rights that the law of your country gives you as a consumer."),
    ("h2", "11. Changes to these terms"),
    ("p", "We may update these terms. The date at the top shows the latest version. If a change is important we will tell you in the game. Playing after a change means you accept it."),
    ("h2", "12. Contact"),
    ("p", "Use the developer email shown on the game's page in your app store. See also the " + PRI + "Privacy Policy</a>."),
]

TERMS_AR = [
    ("h1", "شروط الاستخدام"), ("lead", "آخر تحديث: ديسمبر 2026"),
    ("p", "هذه الشروط هي الاتفاق بينك وبين مطوّر لعبة Crown 96 (&quot;اللعبة&quot;). بتثبيت اللعبة أو إنشاء حساب أو اللعب فأنت توافق عليها. إن لم توافق فالرجاء عدم استخدام اللعبة."),
    ("h2", "1. من يحق له اللعب"),
    ("p", "يجب ألا يقل عمرك عن 13 سنة، وأن يناسب عمرك التصنيف العمري المعروض للعبة في متجر التطبيقات. إن كنت دون 18 سنة فيجب أن يوافق ولي أمرك على هذه الشروط."),
    ("h2", "2. حسابك"),
    ("p", "تسجل الدخول بحساب Crown 96 (بريد وكلمة مرور) أو Google أو Apple. احتفظ بكلمة المرور لنفسك، فأنت مسؤول عما يحدث في حسابك. يمكنك تسجيل الخروج والدخول بحساب آخر على الجهاز نفسه. يمكنك حذف حسابك في أي وقت من داخل اللعبة (Settings ثم Account) أو من " + ACC + "صفحة الحساب</a>."),
    ("h2", "3. الأسماء واللعب النزيه"),
    ("p", "أسماء اللاعبين من أحرف وأرقام فقط، ولا يجوز أن تسيء أو تنتحل شخصية أحد أو تضلل. تتعهد بعدم الغش، وعدم استخدام برامج آلية أو نسخ معدلة من اللعبة، وعدم استغلال الأخطاء عمدا، وعدم بيع الحسابات أو تبادلها، وعدم إفساد لعب الآخرين. يحق لنا تغيير اسم الحساب المخالف أو إيقافه أو إغلاقه، وحذف نتائجه من الترتيب والفعاليات."),
    ("h2", "4. المحادثة"),
    ("p", "كن محترما. لا كراهية ولا مضايقة ولا تهديد ولا محتوى جنسي ولا رسائل مزعجة ولا نشر معلومات شخصية. يمكن للاعبين الإبلاغ عن الرسائل ونراجعها نحن. تُحذف الرسائل تلقائيا بعد نحو 7 أيام."),
    ("h2", "5. الذهب والجواهر والعناصر"),
    ("p", "الذهب والجواهر والمفاتيح والقادة والملصقات وسائر العناصر جزء من اللعبة. ليست لها قيمة مالية حقيقية ولا تُستبدل بالمال، وهي مرخصة لك للعب وليست مبيعة لك. يحق لنا تغيير طريقة عملها وأسعارها وقوتها حفاظا على توازن اللعبة."),
    ("h2", "6. المشتريات والإعلانات"),
    ("p", "المشتريات تتم عبر متجر التطبيقات (Google Play أو App Store) وفق قواعده ومنها قواعد الاسترداد. أما المشتريات من متجر الموقع الرسمي (crownbot.app/shop.html) فيتولاها شريك الدفع الذي يعرض شروطه وقواعد الاسترداد عند الدفع، وتُضاف العناصر إلى الحساب الذي سجلت الدخول به. لا نرى نحن بيانات بطاقتك أبداً. الإعلانات اختيارية: أنت تختار مشاهدة إعلان مقابل مكافأة."),
    ("h2", "7. الفعاليات والجوائز"),
    ("p", "الفعاليات مثل World Boss وCivilization War تعمل في أوقات محددة وجوائزها داخل اللعبة فقط. إذا كانت جوائز فعالية ما بالحظ، فنسبة كل جائزة تُعرض في اللعبة قبل المشاركة."),
    ("h2", "8. الملكية"),
    ("p", "اللعبة ورسومها وشخصياتها وموسيقاها ونصوصها وشيفرتها ملك للمطوّر أو مستخدمة بترخيص. لك إذن شخصي غير قابل للتحويل باللعب. يمكنك مشاركة صور ومقاطع من لعبك."),
    ("h2", "9. التغييرات والتوفر"),
    ("p", "اللعبة تُحدَّث كثيرا وقد تتغير أو تتوقف مؤقتا أو نهائيا. نحاول إبقاءها تعمل، لكنها مقدمة &quot;كما هي&quot; دون وعد بأن تكون متاحة دائما أو خالية من الأخطاء. المزايا المتصلة تحتاج اتصالا بالإنترنت."),
    ("h2", "10. المسؤولية"),
    ("p", "بقدر ما يسمح به القانون، لا يتحمل المطوّر مسؤولية الخسائر غير المباشرة، أو ضياع التقدم لأسباب خارجة عن إرادتنا، أو المشاكل الناتجة عن جهازك أو اتصالك. لا شيء هنا ينتقص من الحقوق التي يمنحها لك قانون بلدك بصفتك مستهلكا."),
    ("h2", "11. تغيير هذه الشروط"),
    ("p", "قد نحدّث هذه الشروط، والتاريخ أعلاه يبين آخر نسخة. إن كان التغيير مهما نخبرك داخل اللعبة. استمرارك في اللعب بعد التغيير يعني موافقتك."),
    ("h2", "12. التواصل"),
    ("p", "استخدم بريد المطوّر المعروض في صفحة اللعبة في متجر التطبيقات. انظر أيضا " + PRI + "سياسة الخصوصية</a>."),
]

PRIV_EN = [
    ("h1", "Privacy Policy"), ("lead", "Last updated: December 2026"),
    ("p", "Crown 96 (&quot;the game&quot;) is made by an independent developer. This policy explains what the game collects, why, and how you can delete it."),
    ("h2", "Your account"),
    ("p", "To play you sign in with a Crown 96 account (email and password), Google or Apple. Accounts run on Google Firebase. We store your email address and a random account ID. Your password is kept by Firebase in protected form; we cannot read it."),
    ("h2", "Your saved game"),
    ("p", "Your hero, items, progress and settings are saved on your device and, when you are signed in, a copy is kept on our server under your account, so that you find your kingdom again on another phone or after signing out."),
    ("h2", "Profile, names and chat"),
    ("p", "We store your public profile (the name you choose, class, level, best stage, avatar, frame and bio), the name you hold so that nobody else can take it, the chat messages you send with their time, and reports you send about other players. Chat messages are deleted automatically about 7 days after they are sent. Reports are kept while we review them."),
    ("h2", "Online battles and events"),
    ("p", "When you play the Arena or a weekend event, our game server receives your account ID, name, civilization, rank and scores to match players and to show rankings."),
    ("h2", "Ads and purchases"),
    ("p", "Ads are optional: you choose to watch a rewarded ad to get in-game gold. When real ads are enabled they are served by Google AdMob, which may collect a device advertising ID under Google's policy. Purchases are handled by your app store, or by our payment partner on the web shop, which receives your account id and the item; we never see your card details."),
    ("h2", "Sharing"),
    ("p", "We do not sell your data. Data is processed by our service providers (Google Firebase, AdMob, the app stores and the host of our game server). All traffic is encrypted."),
    ("h2", "Children"),
    ("p", "The game is meant for players aged 13 and over, and for the age rating shown in your app store."),
    ("h2", "Deleting your data"),
    ("p", "In the game: Settings, Account, Delete account. On the web: the " + ACC + "account page</a>, sign in and choose Delete account. Both remove your account, your saved game, your profile and your name. You can also email the developer address shown on the game's app store page with the subject &quot;Delete my Crown 96 data&quot;; we delete it within 30 days."),
    ("h2", "Contact"),
    ("p", "Use the developer email on the game's app store page."),
]

PRIV_AR = [
    ("h1", "سياسة الخصوصية"), ("lead", "آخر تحديث: ديسمبر 2026"),
    ("p", "لعبة Crown 96 (&quot;اللعبة&quot;) من صنع مطوّر مستقل. توضح هذه السياسة ما تجمعه اللعبة ولماذا وكيف تحذفه."),
    ("h2", "حسابك"),
    ("p", "للعب تسجل الدخول بحساب Crown 96 (بريد وكلمة مرور) أو Google أو Apple. الحسابات تعمل على Google Firebase. نحفظ بريدك الإلكتروني ورقما عشوائيا للحساب. كلمة المرور تحفظها Firebase بصورة محمية ولا نستطيع قراءتها."),
    ("h2", "لعبتك المحفوظة"),
    ("p", "بطلك وعناصرك وتقدمك وإعداداتك تُحفظ على جهازك، وعند تسجيل الدخول تُحفظ نسخة على خادمنا تحت حسابك، لتجد مملكتك على هاتف آخر أو بعد تسجيل الخروج."),
    ("h2", "الملف والأسماء والمحادثة"),
    ("p", "نحفظ ملفك العام (الاسم الذي تختاره، الفئة، المستوى، أفضل مرحلة، الصورة، الإطار والنبذة)، والاسم الذي تحمله حتى لا يأخذه غيرك، ورسائل المحادثة التي ترسلها مع وقتها، والبلاغات التي ترسلها عن لاعبين آخرين. تُحذف رسائل المحادثة تلقائيا بعد نحو 7 أيام. تبقى البلاغات ما دمنا نراجعها."),
    ("h2", "المعارك المتصلة والفعاليات"),
    ("p", "عند لعب الساحة أو فعالية نهاية الأسبوع يستقبل خادم اللعبة رقم حسابك واسمك وحضارتك ومرتبتك ونتائجك لمطابقة اللاعبين وعرض الترتيب."),
    ("h2", "الإعلانات والمشتريات"),
    ("p", "الإعلانات اختيارية: أنت تختار مشاهدة إعلان للحصول على ذهب داخل اللعبة. عند تفعيل الإعلانات الحقيقية تقدمها Google AdMob، وقد تجمع معرّف الإعلانات للجهاز وفق سياسة Google. المشتريات تتم عبر متجر التطبيقات، أو عبر شريك الدفع في متجر الموقع الذي يستلم معرّف حسابك والعنصر المشترى، ولا نرى نحن بيانات بطاقتك."),
    ("h2", "المشاركة"),
    ("p", "لا نبيع بياناتك. تعالج البيانات الجهات التي تقدم لنا الخدمة (Google Firebase وAdMob ومتاجر التطبيقات ومستضيف خادم اللعبة). كل الاتصال مشفّر."),
    ("h2", "الأطفال"),
    ("p", "اللعبة موجهة لمن عمره 13 سنة فأكثر، ووفق التصنيف العمري المعروض في متجر التطبيقات."),
    ("h2", "حذف بياناتك"),
    ("p", "في اللعبة: Settings ثم Account ثم Delete account. على الموقع: " + ACC + "صفحة الحساب</a>، سجّل الدخول واختر حذف الحساب. كلاهما يحذف حسابك ولعبتك المحفوظة وملفك واسمك. ويمكنك أيضا مراسلة بريد المطوّر المعروض في صفحة اللعبة في المتجر بعنوان &quot;Delete my Crown 96 data&quot;، ونحذفها خلال 30 يوما."),
    ("h2", "التواصل"),
    ("p", "استخدم بريد المطوّر في صفحة اللعبة في متجر التطبيقات."),
]


def part(rows, cls, hidden):
    out = ['<div class="%s"%s>' % (cls, " hidden" if hidden else "")]
    for kind, text in rows:
        if kind == "lead":
            out.append('<p class="lead">%s</p>' % text)
        else:
            out.append("<%s>%s</%s>" % (kind, text, kind))
    out.append("</div>")
    return "\n".join(out) + "\n"


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    site = os.path.join(root, "website")
    with open(os.path.join(site, "terms.html"), "w", encoding="utf-8") as f:
        f.write(HEAD % dict(title="Crown 96 Terms of Service", desc="The rules for playing Crown 96.", c_t=CUR, c_p="")
                + part(TERMS_EN, "l-en", False) + part(TERMS_AR, "l-ar", True) + FOOT)
    with open(os.path.join(site, "privacy.html"), "w", encoding="utf-8") as f:
        f.write(HEAD % dict(title="Crown 96 Privacy Policy", desc="What Crown 96 collects, why, and how to delete it.", c_t="", c_p=CUR)
                + part(PRIV_EN, "l-en", False) + part(PRIV_AR, "l-ar", True) + FOOT)
    md = ["# Crown 96 Privacy Policy", "", "_Last updated: December 2026_", ""]
    for kind, text in PRIV_EN[2:]:
        text = re.sub(r"<a href='account.html'>([^<]*)</a>", r"\1 (https://crownbot.app/account.html)", text).replace("&quot;", '"')
        md += ["## " + text if kind == "h2" else text, ""]
    with open(os.path.join(root, "PRIVACY_POLICY.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(md))
    print("terms.html, privacy.html, PRIVACY_POLICY.md")


if __name__ == "__main__":
    main()
