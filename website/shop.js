"use strict";
// Crown 96 web shop: draws the gem packs from shop.json, item sheet, Buy Now.
// Buy Now asks the game server named in shop.json "checkout" (server/shop.js) for an Xsolla
// payment window for the signed-in player, then opens it. After paying, Xsolla sends the player
// back to shop.html?paid=1 and the gems arrive as a letter in the game's Mail.
(function () {
  var $ = function (id) { return document.getElementById(id); };
  var data = null;
  var me = null;
  try { me = JSON.parse(sessionStorage.getItem("c96_me") || "null"); } catch (e) { me = null; }
  var BAG = '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M5 8h14l-1 12H6L5 8zm4 0V6a3 3 0 0 1 6 0v2"/></svg>';
  var W = {
    en: { gems: "gems", base: "In the game", web: "Web extra", total: "You get", price: "Price", details: "Item details", buy: "Buy now",
          best: "BEST VALUE", extra: "Extra", inside: "Contents", signin: "Sign in first so we know which account gets the gems.",
          soon: "The web shop opens very soon. Thank you for your patience!", signed: "Signed in as", wait: "Opening the secure payment page...", fail: "That did not work. Please try again in a minute.", account: "Make a Crown 96 account first (Account page), then buy.", paid: "Thank you! Your gems are waiting in the game: open Mail and press Claim." },
    ar: { gems: "جوهرة", base: "داخل اللعبة", web: "إضافة الموقع", total: "تحصل على", price: "السعر", details: "تفاصيل العنصر", buy: "اشترِ الآن",
          best: "أفضل قيمة", extra: "إضافي", inside: "المحتوى", signin: "سجّل الدخول أولاً لنعرف أي حساب تصله الجواهر.",
          soon: "يفتح متجر الموقع قريباً جداً. شكراً لصبرك!", signed: "مسجّل باسم", wait: "جارٍ فتح صفحة الدفع الآمنة...", fail: "لم تنجح العملية. حاول مرة أخرى بعد دقيقة.", account: "أنشئ حساب Crown 96 أولاً (صفحة الحساب) ثم اشترِ.", paid: "شكراً لك! جواهرك تنتظرك في اللعبة: افتح البريد واضغط Claim." }
  };
  function w(k) { return (W[C96.lang()] || W.en)[k]; }
  function name(it) { return C96.lang() === "ar" ? it.ar : it.en; }
  function total(it) { return Math.round(it.gems * (1 + (data.web_extra || 0) / 100)); }
  function num(n) { return n.toLocaleString(C96.lang() === "ar" ? "ar" : "en"); }
  function el(tag, cls, txt) { var e = document.createElement(tag); if (cls) e.className = cls; if (txt != null) e.textContent = txt; return e; }
  function art(it) {
    var a = el("div", "art");
    a.style.background = "radial-gradient(circle at 50% 45%, " + it.c + " 0%, #1a110a 78%)";
    var img = el("img"); img.src = it.img; img.alt = ""; a.appendChild(img);
    a.appendChild(el("span", "count", "x" + num(total(it))));
    return a;
  }
  function buyBtn(it) {
    var b = el("button", "btn buy"); b.type = "button";
    b.innerHTML = BAG; b.appendChild(el("span", "", "USD " + it.usd.toFixed(2)));
    b.addEventListener("click", function (e) { e.stopPropagation(); buy(it); });
    return b;
  }
  function draw() {
    if (!data) return;
    var f = data.featured;
    if (f) { $("featured").hidden = false; $("feat_txt").textContent = C96.lang() === "ar" ? f.ar : f.en; $("feat_img").src = f.img; }
    var box = $("packs"); box.textContent = "";
    data.items.forEach(function (it) {
      var c = el("article", "pack"); c.tabIndex = 0;
      if (data.web_extra) c.appendChild(el("span", "ribbon", w("extra") + " " + data.web_extra + "%"));
      if (it.best) c.appendChild(el("span", "best", w("best")));
      c.appendChild(art(it));
      var b = el("div", "body");
      b.appendChild(el("h3", "", name(it)));
      b.appendChild(el("p", "sub", num(total(it)) + " " + w("gems")));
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
    row(dl, w("base"), num(it.gems) + " " + w("gems"));
    if (data.web_extra) row(dl, w("web"), "+" + data.web_extra + "% (" + num(total(it) - it.gems) + ")");
    row(dl, w("total"), num(total(it)) + " " + w("gems"));
    row(dl, w("price"), "USD " + it.usd.toFixed(2), "price");
    s.appendChild(dl); s.appendChild(buyBtn(it));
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
      n.textContent = w(x.status === 503 ? "soon" : x.status === 403 ? "account" : "fail");
    }).catch(function () { n.className = "note bad"; n.textContent = w("fail"); });
  }
  $("sheet").addEventListener("click", function (e) { if (e.target === $("sheet")) close(); });
  document.addEventListener("keydown", function (e) { if (e.key === "Escape") close(); });
  document.addEventListener("c96lang", draw);
  fetch("shop.json", { cache: "no-cache" }).then(function (r) { return r.json(); }).then(function (j) {
    data = j; draw();
    if (/[?&]paid=1/.test(location.search) && $("packs")) {
      var p = el("p", "note good paid"); p.id = "paid";
      $("packs").parentNode.insertBefore(p, $("packs"));
      var say = function () { p.textContent = w("paid"); };
      say(); document.addEventListener("c96lang", say);
    }
  });
})();
