"use strict";
// Crown 96 web shop: draws the daily chests, supplies and gem packs from shop.json, item sheet, Buy Now.
// Buy Now asks the game server named in shop.json "checkout" (server/shop.js) for an Xsolla
// payment window for the signed-in player, then opens it. After paying, Xsolla sends the player
// back to shop.html?paid=1 and the gems arrive as a letter in the game's Mail.
(function () {
  var $ = function (id) { return document.getElementById(id); };
  var data = null;
  var me = null;
  var tab = "daily";   // daily | supply | gems
  try { me = JSON.parse(sessionStorage.getItem("c96_me") || "null"); } catch (e) { me = null; }
  var BAG = '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M5 8h14l-1 12H6L5 8zm4 0V6a3 3 0 0 1 6 0v2"/></svg>';
  var W = {
    en: { gems: "gems", base: "In the game", web: "Web extra", total: "You get", price: "Price", details: "Item details", buy: "Buy now",
          best: "BEST VALUE", extra: "Extra", inside: "Contents", signin: "Sign in first so we know which account gets the order.",
          soon: "The web shop opens very soon. Thank you for your patience!", signed: "Signed in as", wait: "Opening the secure payment page...", fail: "That did not work. Please try again in a minute.", account: "Make a Crown 96 account first (Account page), then buy.", paid: "Thank you! Your order is waiting in the game: open Mail and press Claim.",
          first: "First purchase of this pack: %n more gems", now: "Now", also: "Also inside", len: "Lasts", days: "days", today: "You already bought this today. Come back after 00:00 UTC.",
          next: "New chests in", save: "SAVE", deal: "Offer of the day", dealtxt: "All three chests of today together", today_only: "Ends in",
          n_daily: "Each chest can be bought once a day.", n_supply: "Gems now, then a gift to claim in the game every day. A missed day is lost.",
          gift: "Your free daily gift", giftsub: "# gems, every day, sent to your mail in the game.", giftnext: "Next gift in", giftsign: "Sign in to take it", gifttake: "Take the gift", gifttaken: "Taken today", giftwait: "One moment...",
          giftok: "It is on its way: open Mail in the game and press Claim.", gifthad: "You already took today's gift. It is in your mail in the game.", giftacc: "Make a Crown 96 account first (Account page), then take the gift.",
          pass: "Battle Pass", passin: "opens in # days", passleft: "# days left", passtxt: "# levels of prizes, missions to play, and the season's commander: @.", passbtn: "Get gems (# in the game)" },
    ar: { gems: "جوهرة", base: "داخل اللعبة", web: "إضافة الموقع", total: "تحصل على", price: "السعر", details: "تفاصيل العنصر", buy: "اشترِ الآن",
          best: "أفضل قيمة", extra: "إضافي", inside: "المحتوى", signin: "سجّل الدخول أولاً لنعرف أي حساب يصله الطلب.",
          soon: "يفتح متجر الموقع قريباً جداً. شكراً لصبرك!", signed: "مسجّل باسم", wait: "جارٍ فتح صفحة الدفع الآمنة...", fail: "لم تنجح العملية. حاول مرة أخرى بعد دقيقة.", account: "أنشئ حساب Crown 96 أولاً (صفحة الحساب) ثم اشترِ.", paid: "شكراً لك! طلبك ينتظرك في اللعبة: افتح البريد واضغط Claim.",
          first: "أول شراء لهذه الحزمة: %n جوهرة إضافية", now: "فورًا", also: "وفيه أيضًا", len: "المدة", days: "يومًا", today: "اشتريت هذا اليوم. عد بعد الساعة 00:00 بتوقيت UTC.",
          next: "صناديق جديدة بعد", save: "وفّر", deal: "عرض اليوم", dealtxt: "صناديق اليوم الثلاثة معًا", today_only: "ينتهي بعد",
          n_daily: "يُشترى كل صندوق مرة في اليوم.", n_supply: "جواهر فورًا، ثم هدية تستلمها داخل اللعبة كل يوم. اليوم الذي يفوتك تضيع هديته.",
          gift: "هديتك اليومية المجانية", giftsub: "# جواهر كل يوم، تصل إلى بريدك داخل اللعبة.", giftnext: "الهدية القادمة بعد", giftsign: "سجّل الدخول لتأخذها", gifttake: "خذ الهدية", gifttaken: "أخذتها اليوم", giftwait: "لحظة...",
          giftok: "هديتك في الطريق: افتح البريد داخل اللعبة واضغط Claim.", gifthad: "أخذت هدية اليوم من قبل، وهي في بريدك داخل اللعبة.", giftacc: "أنشئ حساب Crown 96 أولاً (صفحة الحساب) ثم خذ الهدية.",
          pass: "تذكرة المعركة", passin: "تفتح بعد # يوم", passleft: "بقي # يوم", passtxt: "# مستوى من الجوائز، ومهمات تلعبها، وقائد الموسم: @.", passbtn: "احصل على الجواهر (سعرها # داخل اللعبة)" }
  };
  function w(k) { return (W[C96.lang()] || W.en)[k]; }
  function name(it) { return C96.lang() === "ar" ? it.ar : it.en; }
  function inside(it) { return C96.lang() === "ar" ? it.in_ar : it.in_en; }
  function first(it) { return w("first").replace("%n", num(it.gems)); }   // the game adds it when the letter is claimed
  function total(it) { return it.tab ? it.gems : Math.round(it.gems * (1 + (data.web_extra || 0) / 100)); }
  function num(n) { return n.toLocaleString(C96.lang() === "ar" ? "ar" : "en"); }
  function el(tag, cls, txt) { var e = document.createElement(tag); if (cls) e.className = cls; if (txt != null) e.textContent = txt; return e; }
  function art(it) {
    var a = el("div", "art");
    a.style.background = "radial-gradient(circle at 50% 45%, " + it.c + " 0%, #24101e 78%)";
    if (it.tab === "supply") a.classList.add("full");
    var img = el("img"); img.src = it.img; img.alt = ""; a.appendChild(img);
    a.appendChild(el("span", "count", "x" + num(total(it))));
    return a;
  }
  function buyBtn(it) {
    var b = el("button", "btn buy"); b.type = "button";
    b.innerHTML = BAG; if (it.old) b.appendChild(el("s", "", it.old.toFixed(2)));
    b.appendChild(el("span", "", "USD " + it.usd.toFixed(2)));
    b.addEventListener("click", function (e) { e.stopPropagation(); buy(it); });
    return b;
  }
  function off(it) { return it.old ? Math.round((1 - it.usd / it.old) * 100) : 0; }
  // the day of the daily chests turns at 00:00 UTC, in the game and on the server
  function left() {
    var s = Math.floor((86400000 - Date.now() % 86400000) / 1000);
    return [s / 3600, s / 60 % 60, s % 60].map(function (v) { return String(Math.floor(v)).padStart(2, "0"); }).join(":");
  }
  function clock(word) {
    var p = el("span", "clock", w(word) + " "), b = el("b", "", left()); b.dir = "ltr"; p.appendChild(b);
    return p;
  }
  setInterval(function () { var t = left(); document.querySelectorAll(".clock b").forEach(function (b) { b.textContent = t; }); }, 1000);
  function deal() {
    var it = data.offers.filter(function (o) { return o.old; })[0], box = $("deal");
    if (!it) return;
    box.textContent = ""; box.hidden = false;
    var i = el("img"); i.src = it.img; i.alt = ""; box.appendChild(i);
    var d = el("div"); d.appendChild(el("small", "", w("deal"))); d.appendChild(el("h2", "", w("dealtxt")));
    var p = el("p", "", num(total(it)) + " " + w("gems") + " "); p.appendChild(el("span", "off", w("save") + " " + num(off(it)) + "%"));
    d.appendChild(p); d.appendChild(clock("today_only")); box.appendChild(d); box.appendChild(buyBtn(it));
  }
  // The free daily gift: shown only while the game server gives it out. Its state on this device is
  // kept for the day, so the card says "taken" after a reload; the server is what really decides.
  var gift = null, gift_msg = "", gift_busy = false;
  function giftKey() { return "c96_gift_" + (me ? me.uid || me.email || "" : ""); }
  function giftDay() { return String(Math.floor(Date.now() / 86400000)); }
  function giftBox() {
    var box = $("gift");
    if (!box) return;
    box.hidden = !gift || !gift.open;
    if (box.hidden) return;
    var taken = me && localStorage.getItem(giftKey()) === giftDay();
    box.textContent = "";
    var i = el("img"); i.src = "img/shop/gems_1.webp"; i.alt = ""; box.appendChild(i);
    var d = el("div"); d.appendChild(el("h2", "", w("gift"))); d.appendChild(el("p", "", w("giftsub").replace("#", num(gift.gems)))); d.appendChild(clock("giftnext")); box.appendChild(d);
    if (gift_msg) { var n = el("p", "say", w(gift_msg)); n.setAttribute("role", "status"); d.appendChild(n); }
    var b = el("button", "btn", w(taken ? "gifttaken" : gift_busy ? "giftwait" : me ? "gifttake" : "giftsign")); b.type = "button"; b.disabled = !!taken || gift_busy;
    b.addEventListener("click", takeGift); box.appendChild(b);
  }
  function takeGift() {
    if (!me) { location.href = "account.html?next=shop.html"; return; }
    if (gift_busy) return;
    gift_busy = true; gift_msg = ""; giftBox();
    (window.FB ? FB.fresh(me) : Promise.resolve(me)).then(function (s) {
      return fetch(data.checkout + "/shop/gift", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ token: s.token }) });
    }).then(function (r) {
      if (r.status === 200 || r.status === 409) localStorage.setItem(giftKey(), giftDay());
      if (r.status === 200 && window.C96) C96.gold($("gift"));
      gift_msg = r.status === 200 ? "giftok" : r.status === 409 ? "gifthad" : r.status === 401 ? "giftsign" : r.status === 403 ? "giftacc" : r.status === 503 ? "soon" : "fail";
      if (r.status === 401) setTimeout(function () { location.href = "account.html?next=shop.html"; }, 1400);
    }).catch(function () { gift_msg = "fail"; }).then(function () { gift_busy = false; giftBox(); });
  }
  // The Battle Pass of the season: from a week before it opens until it ends.
  function season() {
    var s = data.season, box = $("season");
    if (!box) return;
    var at = s && s.start ? Date.parse(s.start + "T00:00:00Z") : NaN, day = Math.floor((Date.now() - at) / 86400000);
    box.hidden = !(day >= -7 && day < s.days);
    if (box.hidden) return;
    var ar = C96.lang() === "ar";
    box.textContent = "";
    var i = el("img"); i.src = s.img; i.alt = ""; box.appendChild(i);
    var d = el("div"); d.appendChild(el("small", "", w("pass") + " · " + w(day < 0 ? "passin" : "passleft").replace("#", num(day < 0 ? -day : s.days - day))));
    d.appendChild(el("h2", "", ar ? s.ar : s.en));
    d.appendChild(el("p", "", w("passtxt").replace("#", num(s.levels)).replace("@", ar ? s.hero_ar : s.hero_en)));
    box.appendChild(d);
    var b = el("button", "btn", w("passbtn").replace("#", num(s.gems))); b.type = "button";
    b.addEventListener("click", function () { tab = "gems"; draw(); document.querySelector(".shop-tabs").scrollIntoView({ behavior: "smooth" }); }); box.appendChild(b);
  }
  // the gem pack that gives the most gems for a dollar
  function bestPack() { return data.items.reduce(function (a, b) { return total(b) / b.usd > total(a) / a.usd ? b : a; }); }
  function draw() {
    if (!data) return;
    deal(); giftBox(); season();
    var f = data.featured;
    if (f) { $("featured").hidden = false; $("feat_txt").textContent = C96.lang() === "ar" ? f.ar : f.en; $("feat_img").src = f.img; }
    var box = $("packs"); box.textContent = "";
    document.querySelectorAll(".shop-tabs button").forEach(function (b) { b.setAttribute("aria-selected", String(b.dataset.tab === tab)); });
    $("tab_note").hidden = tab === "gems"; if (tab !== "gems") { $("tab_txt").textContent = w("n_" + tab) + " "; if (tab === "daily") $("tab_txt").appendChild(clock("next")); $("tab_note").style.backgroundImage = "url(img/shop/" + tab + "_banner.webp)"; }
    (tab === "gems" ? data.items : data.offers.filter(function (o) { return o.tab === tab; })).forEach(function (it) {
      var c = el("article", "pack"); c.tabIndex = 0;
      if (data.web_extra && !it.tab) c.appendChild(el("span", "ribbon", w("extra") + " " + data.web_extra + "%"));
      if (it === bestPack()) c.appendChild(el("span", "best", w("best")));
      if (it.old) c.appendChild(el("span", "best", w("save") + " " + num(off(it)) + "%"));
      c.appendChild(art(it));
      var b = el("div", "body");
      b.appendChild(el("h3", "", name(it)));
      b.appendChild(el("p", "sub", (it.tab === "supply" ? w("now") + ": " : "") + num(total(it)) + " " + w("gems")));
      if (it.tab) inside(it).forEach(function (t) { b.appendChild(el("p", "in", t)); });
      if (!it.tab) b.appendChild(el("p", "in first", first(it)));
      b.appendChild(buyBtn(it));
      c.appendChild(b);
      c.addEventListener("click", function () { sheet(it); });
      c.addEventListener("keydown", function (e) { if (e.key === "Enter") sheet(it); });
      box.appendChild(c);
    });
    $("sign_out_txt").hidden = !!me; $("sign_btn").hidden = !!me;
    $("sign_in_txt").hidden = !me;
    if (me) $("sign_in_txt").textContent = w("signed") + " " + me.email;
  }
  function row(dl, k, v, cls) { var d = el("div"); d.appendChild(el("dt", "", k)); d.appendChild(el("dd", cls || "", v)); dl.appendChild(d); }
  function sheet(it) {
    var bg = $("sheet"); bg.textContent = "";
    var s = el("div", "sheet"); s.setAttribute("role", "dialog"); s.setAttribute("aria-modal", "true");
    var h = el("header"); h.appendChild(el("span")); h.appendChild(el("b", "", w("details")));
    var x = el("button", "x", "×"); x.type = "button"; x.setAttribute("aria-label", "Close"); x.addEventListener("click", close); h.appendChild(x);
    s.appendChild(h); s.appendChild(art(it)); s.appendChild(el("h2", "", name(it)));
    var dl = el("dl", "rows");
    if (it.tab) {
      inside(it).forEach(function (t) { row(dl, w("also"), t); });
      if (it.days > 1) row(dl, w("len"), num(it.days) + " " + (C96.lang() === "ar" && it.days < 11 ? "أيام" : w("days")));
    } else row(dl, w("base"), num(it.gems) + " " + w("gems"));
    if (data.web_extra && !it.tab) row(dl, w("web"), "+" + data.web_extra + "% (" + num(total(it) - it.gems) + ")");
    row(dl, it.tab ? w("now") : w("total"), num(total(it)) + " " + w("gems"));
    row(dl, w("price"), "USD " + it.usd.toFixed(2), "price");
    s.appendChild(dl);
    s.appendChild(el("p", "in", it.tab ? w("n_" + it.tab) : first(it)));
    s.appendChild(buyBtn(it));
    s.appendChild(el("p", "note", "")).id = "buy_note";
    bg.appendChild(s); bg.hidden = false; x.focus();
  }
  function close() { $("sheet").hidden = true; }
  function buy(it) {
    if ($("sheet").hidden) sheet(it);
    var n = $("buy_note");
    if (!me) { n.className = "note bad"; n.textContent = w("signin"); setTimeout(function () { location.href = "account.html?next=shop.html"; }, 1400); return; }
    if (!data.checkout) { n.className = "note good"; n.textContent = w("soon"); return; }
    n.className = "note"; n.textContent = w("wait");
    // the game server checks the sign-in and asks Xsolla for this player's payment window
    var go = window.FB ? FB.fresh(me) : Promise.resolve(me);
    go.then(function (s) {
      return fetch(data.checkout + "/shop/token", { method: "POST", headers: { "content-type": "application/json" },
        body: JSON.stringify({ sku: it.pid, token: s.token, lang: C96.lang() }) });
    }).then(function (r) {
      return r.json().catch(function () { return {}; }).then(function (j) { return { status: r.status, j: j }; });
    }).then(function (x) {
      if (x.status === 200 && x.j.url) { location.href = x.j.url; return; }
      if (x.status === 401) { n.className = "note bad"; n.textContent = w("signin"); setTimeout(function () { location.href = "account.html?next=shop.html"; }, 1400); return; }
      n.className = x.status === 503 ? "note good" : "note bad";
      n.textContent = w(x.status === 503 ? "soon" : x.status === 403 ? "account" : x.status === 409 ? "today" : "fail");
    }).catch(function () { n.className = "note bad"; n.textContent = w("fail"); });
  }
  document.querySelectorAll(".shop-tabs button").forEach(function (b) { b.addEventListener("click", function () { tab = b.dataset.tab; draw(); }); });
  $("sheet").addEventListener("click", function (e) { if (e.target === $("sheet")) close(); });
  document.addEventListener("keydown", function (e) { if (e.key === "Escape") close(); });
  document.addEventListener("c96lang", draw);
  fetch("shop.json", { cache: "no-cache" }).then(function (r) { return r.json(); }).then(function (j) {
    data = j; draw();
    if (j.gift && j.checkout) fetch(j.checkout + "/shop/gift").then(function (r) { return r.ok ? r.json() : null; }).then(function (g) { gift = g; giftBox(); }).catch(function () {});
    if (/[?&]paid=1/.test(location.search) && $("packs")) {
      var p = el("p", "note good paid"); p.id = "paid";
      $("packs").parentNode.insertBefore(p, $("packs"));
      var say = function () { p.textContent = w("paid"); };
      say(); document.addEventListener("c96lang", say);
    }
  });
})();
