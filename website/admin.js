"use strict";
// Crown 96 admin page (Yahya): opens only for an account listed in Firestore admins/{uid}.
// Tickets (answer, close), players (look up, ban), chat reports, a letter to every player.
(function () {
  var $ = function (id) { return document.getElementById(id); };
  function el(tag, cls, txt) { var e = document.createElement(tag); if (cls) e.className = cls; if (txt != null) e.textContent = txt; return e; }
  function when(d) { return d instanceof Date ? d.toLocaleString("ar", { dateStyle: "medium", timeStyle: "short" }) : ""; }
  function say(id, txt, good) { $(id).textContent = txt || ""; $(id).className = "note" + (txt ? (good ? " good" : " bad") : ""); }
  var CAT = { account: "الحساب", purchase: "الشراء", bug: "خلل", idea: "اقتراح", other: "أخرى" };
  var ST = { open: "مفتوحة", answered: "تم الرد", closed: "مغلقة" };
  var s = FB.session();

  async function gate() {
    if (!s || s.guest) { $("gate_txt").textContent = "سجّل الدخول بحسابك أولاً."; $("gate_btn").hidden = false; return; }
    var a = null;
    try { a = await FB.get(s, "admins/" + s.uid); } catch (e) { a = null; }
    if (!a) { $("gate_txt").textContent = "هذا الحساب ليس حساب إدارة (" + s.email + ")."; return; }
    $("gate").hidden = true; $("app").hidden = false;
    tickets(); counts();
  }

  // ---------- tabs
  document.querySelectorAll("[data-tab]").forEach(function (b) {
    b.addEventListener("click", function () {
      document.querySelectorAll("[data-tab]").forEach(function (x) { x.setAttribute("aria-selected", String(x === b)); });
      document.querySelectorAll("[data-pane]").forEach(function (p) { p.hidden = p.dataset.pane !== b.dataset.tab; });
      if (b.dataset.tab === "reports") reports();
    });
  });

  // ---------- tickets
  async function counts() {
    try {
      var o = await FB.query(s, "", "tickets", { where: ["status", "EQUAL", "open"], limit: 100 });
      $("open_n").hidden = !o.length; $("open_n").textContent = o.length;
    } catch (e) { /* ignore */ }
  }
  async function tickets() {
    var f = $("tk_filter").value, box = $("tk_list"); box.textContent = "...";
    var ts = [];
    try {
      ts = f === "all" ? await FB.query(s, "", "tickets", { order: ["updated"], limit: 100 })
                       : await FB.query(s, "", "tickets", { where: ["status", "EQUAL", f], limit: 100 });
    } catch (e) { box.textContent = "تعذّر التحميل (" + (e.status || "") + ")"; return; }
    ts.sort(function (a, b) { return b.updated - a.updated; });
    box.textContent = "";
    if (!ts.length) box.appendChild(el("p", "small", "لا توجد تذاكر."));
    ts.forEach(function (t) {
      var d = el("details", "tk"), sm = el("summary");
      sm.appendChild(el("span", "", t.subject));
      sm.appendChild(el("span", "st " + t.status, ST[t.status] || t.status));
      d.appendChild(sm);
      d.appendChild(el("p", "meta", (CAT[t.cat] || t.cat) + " · " + (t.email || "بدون بريد") + " · " + (t.lang === "ar" ? "عربي" : "English") + " · " + when(t.t) + " · uid " + t.uid));
      var m = el("div", "msg"); m.appendChild(el("small", "", "اللاعب")); m.appendChild(document.createTextNode(t.body)); d.appendChild(m);
      var th = el("div"); d.appendChild(th);
      d.addEventListener("toggle", function () { if (d.open && !d.loaded) { d.loaded = true; open(t, th); } });
      box.appendChild(d);
    });
  }
  async function open(t, box) {
    var rs = [];
    try { rs = await FB.query(s, "tickets/" + t._id, "replies", { order: ["t", "ASCENDING"], limit: 100 }); } catch (e) { rs = []; }
    rs.forEach(function (r) {
      var m = el("div", "msg" + (r.from === "team" ? " team" : ""));
      m.appendChild(el("small", "", (r.from === "team" ? "الفريق" : "اللاعب") + " · " + when(r.t)));
      m.appendChild(document.createTextNode(r.body)); box.appendChild(m);
    });
    var ta = el("textarea"); ta.maxLength = 3000; ta.placeholder = t.lang === "ar" ? "اكتب ردك..." : "Write your answer (the player wrote in English)..."; ta.style.marginTop = "10px";
    var row = el("div", "row"); row.style.marginTop = "10px";
    var send = el("button", "btn", "إرسال الرد"); send.type = "button";
    var close = el("button", "btn plain", t.status === "closed" ? "إعادة فتح" : "إغلاق التذكرة"); close.type = "button";
    var del = el("button", "btn danger", "حذف"); del.type = "button";
    var n = el("p", "note");
    row.appendChild(send); row.appendChild(close); row.appendChild(del);
    send.addEventListener("click", async function () {
      var body = ta.value.trim(); if (!body) return;
      send.disabled = true;
      try {
        await FB.commit(s, [
          { path: "tickets/" + t._id + "/replies/" + FB.id(), data: { from: "team", body: body }, serverTime: ["t"], create: true },
          { path: "tickets/" + t._id, data: { status: "answered", last: "team" }, mask: ["status", "last"], serverTime: ["updated"] }
        ]);
        tickets(); counts();
      } catch (e) { n.className = "note bad"; n.textContent = "تعذّر الإرسال (" + (e.status || "") + ")"; send.disabled = false; }
    });
    close.addEventListener("click", async function () {
      try {
        await FB.commit(s, [{ path: "tickets/" + t._id, data: { status: t.status === "closed" ? "open" : "closed", last: t.last }, mask: ["status", "last"], serverTime: ["updated"] }]);
        tickets(); counts();
      } catch (e) { n.className = "note bad"; n.textContent = "تعذّر الحفظ (" + (e.status || "") + ")"; }
    });
    del.addEventListener("click", async function () {
      if (del.dataset.sure !== "1") { del.dataset.sure = "1"; del.textContent = "اضغط مرة أخرى للحذف"; return; }
      try {
        await FB.commit(s, rs.map(function (r) { return { del: true, path: r._path }; }).concat([{ del: true, path: "tickets/" + t._id }]));
        tickets(); counts();
      } catch (e) { n.className = "note bad"; n.textContent = "تعذّر الحذف (" + (e.status || "") + ")"; }
    });
    box.appendChild(ta); box.appendChild(row); box.appendChild(n);
  }
  $("tk_filter").addEventListener("change", tickets);
  $("tk_reload").addEventListener("click", function () { tickets(); counts(); });

  // ---------- players
  var cur = null;
  $("pl_form").addEventListener("submit", async function (e) {
    e.preventDefault();
    var q = $("pl_name").value.trim(); $("pl_box").hidden = true; say("pl_note", "");
    if (!q) return;
    try {
      var uid = q;
      if (/^[A-Za-z0-9]{3,16}$/.test(q)) {
        var nm = await FB.get(s, "names/" + q.toLowerCase());
        if (nm) uid = nm.uid;
      }
      var p = await FB.get(s, "profiles/" + uid);
      if (!p) return say("pl_note", "لم أجد لاعباً بهذا الاسم أو الرقم.");
      var b = await FB.get(s, "banned/" + uid);
      cur = uid;
      var dl = $("pl_dl"); dl.textContent = "";
      [["الاسم", p.name], ["الصنف", p.cls], ["المستوى", p.lvl], ["أفضل مرحلة", p.best], ["النبذة", p.bio], ["رقم الحساب", uid],
       ["الحالة", b ? "محظور: " + (b.why || "") : "غير محظور"]].forEach(function (r) {
        var d = el("div"); d.appendChild(el("dt", "", r[0])); d.appendChild(el("dd", "", r[1] == null ? "-" : String(r[1]))); dl.appendChild(d);
      });
      $("pl_ban").hidden = !!b; $("pl_unban").hidden = !b; $("pl_box").hidden = false;
    } catch (err) { say("pl_note", "تعذّر البحث (" + (err.status || "") + ")"); }
  });
  $("pl_ban").addEventListener("click", async function () {
    try { await FB.commit(s, [{ path: "banned/" + cur, data: { why: $("pl_why").value.trim() }, serverTime: ["t"] }]); say("pl_note", "تم الحظر.", true); $("pl_form").requestSubmit(); }
    catch (e) { say("pl_note", "تعذّر الحظر (" + (e.status || "") + ")"); }
  });
  $("pl_unban").addEventListener("click", async function () {
    try { await FB.commit(s, [{ del: true, path: "banned/" + cur }]); say("pl_note", "أُلغي الحظر.", true); $("pl_form").requestSubmit(); }
    catch (e) { say("pl_note", "تعذّر إلغاء الحظر (" + (e.status || "") + ")"); }
  });

  // ---------- reports
  async function reports() {
    var box = $("rp_list"); box.textContent = "...";
    var rs = [];
    try { rs = await FB.query(s, "", "reports", { limit: 100 }); } catch (e) { box.textContent = "تعذّر التحميل (" + (e.status || "") + ")"; return; }
    box.textContent = "";
    if (!rs.length) box.appendChild(el("p", "small", "لا توجد بلاغات."));
    rs.forEach(function (r) {
      var d = el("div", "tk");
      Object.keys(r).filter(function (k) { return k[0] !== "_"; }).forEach(function (k) {
        var v = r[k]; d.appendChild(el("p", "meta", k + ": " + (v instanceof Date ? when(v) : typeof v === "object" ? JSON.stringify(v) : String(v))));
      });
      var x = el("button", "btn plain", "حذف البلاغ"); x.type = "button";
      x.addEventListener("click", async function () { try { await FB.commit(s, [{ del: true, path: r._path }]); d.remove(); } catch (e) { /* keep */ } });
      d.appendChild(x); box.appendChild(d);
    });
  }
  $("rp_reload").addEventListener("click", reports);

  // ---------- a letter to every player (Firestore mail/, read by the game: see MAIL_GUIDE.md)
  $("ml_send").addEventListener("click", async function () {
    var title = $("ml_title").value.trim(), body = $("ml_body").value.trim();
    if (!title || !body) return say("ml_note", "اكتب العنوان والنص.");
    var data = { title: title, body: body, cat: $("ml_cat").value, from: "Crown 96 Team" };
    var gold = parseInt($("ml_gold").value, 10) || 0, gems = parseInt($("ml_gems").value, 10) || 0, days = parseInt($("ml_days").value, 10) || 0;
    if (gold > 0) data.gold = gold;
    if (gems > 0) data.gems = gems;
    if (days > 0) data.del_days = days;
    var b = $("ml_send");
    if (b.dataset.sure !== "1") { b.dataset.sure = "1"; b.textContent = "متأكد؟ اضغط مرة أخرى للإرسال"; return; }
    b.dataset.sure = ""; b.textContent = "إرسال للجميع"; b.disabled = true;
    try {
      await FB.commit(s, [{ path: "mail/" + FB.id(), data: data, serverTime: ["t"], create: true }]);
      say("ml_note", "أُرسلت الرسالة.", true); $("ml_title").value = ""; $("ml_body").value = "";
    } catch (e) { say("ml_note", "تعذّر الإرسال (" + (e.status || "") + ")"); }
    b.disabled = false;
  });

  gate();
})();
