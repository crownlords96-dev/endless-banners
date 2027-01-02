"use strict";
// Crown 96 website: "Which commander are you?" (quiz.html) and the comparison (compare.html).
// The commanders and the questions are printed into the pages by tools/website_public.py.
(function () {
  function $(q, f) { return (f || document).querySelector(q); }
  function all(q, f) { return Array.prototype.slice.call((f || document).querySelectorAll(q)); }
  function ar() { return window.C96 && C96.lang() === "ar"; }
  function el(tag, cls, text) { var e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; }
  function two(en, a) { var f = document.createDocumentFragment(), x = el("span", "l-en", en), y = el("span", "l-ar", a); x.hidden = ar(); y.hidden = !ar(); f.append(x, y); return f; }
  function put(tag, cls, en, a) { var e = el(tag, cls); e.append(two(en, a)); return e; }
  var men;

  function nearest(v) {
    var best = null, top = -1;
    men.forEach(function (m) {
      if (!m.v) return;
      var dot = 0, len = 0;
      m.v.forEach(function (x, i) { dot += x * v[i]; len += x * x; });
      if (dot / Math.sqrt(len) > top) { top = dot / Math.sqrt(len); best = m; }
    });
    return best;
  }
  var WHY = [["You go first where others stop.", "تتقدم حين يتوقف الآخرون."], ["You win before the battle begins.", "تنتصر قبل أن تبدأ المعركة."], ["Even your enemies respect you.", "حتى أعداؤك يحترمونك."],
    ["No defeat is the last one for you.", "لا هزيمة عندك هي الأخيرة."], ["One clean strike is enough for you.", "تكفيك ضربة واحدة دقيقة."]];

  function quiz() {
    var ask = $("#ask"), out = $("#result"), sets = all("fieldset", ask), dots = all(".steps i", ask), back = $(".back", ask), got = [];
    function show(move) {
      sets.forEach(function (f, i) { f.hidden = i !== got.length; }); dots.forEach(function (d, i) { d.className = i < got.length ? "done" : i === got.length ? "on" : ""; });
      back.hidden = !got.length;
      if (move && sets[got.length]) $("button", sets[got.length]).focus({ preventScroll: true });
    }
    sets.forEach(function (f) { all("button", f).forEach(function (b) { b.addEventListener("click", function () {
      got.push(b.dataset.v.split(",").map(Number));
      if (got.length < sets.length) show(true); else done();
    }); }); });
    back.addEventListener("click", function () { got.pop(); show(true); });
    function done() {
      var v = [0, 0, 0, 0, 0];
      got.forEach(function (g) { g.forEach(function (x, i) { v[i] += x; }); });
      var m = nearest(v), best = 0;
      m.v.forEach(function (x, i) { if (x * v[i] > m.v[best] * v[best]) best = i; });
      ask.hidden = true; out.hidden = false; out.textContent = "";
      out.append(put("small", "", "You are", "أنت"), put("h1", "", m.en, m.ar));
      if (m.t[0]) out.append(put("p", "t", m.t[0], m.t[1]));
      var i = el("img"); i.src = "img/commander/" + m.id + "_card.webp"; i.alt = m.en; i.width = 540; i.height = 960; out.append(i);
      out.append(put("p", "why", WHY[best][0], WHY[best][1]), put("p", "story", m.s[0], m.s[1]));
      var acts = el("div", "acts"), share = put("button", "btn", "Share the result", "شارك النتيجة"), page = put("a", "btn plain", "Meet this commander", "تعرّف على هذا القائد"), again = put("button", "text", "Try again", "أعد المحاولة");
      share.type = again.type = "button"; page.href = "commanders/" + m.slug + ".html";
      share.addEventListener("click", function () {
        var url = new URL("quiz/" + m.slug + ".html", ($('link[rel="canonical"]') || location).href).href, say = ar() ? "أنا " + m.ar + ". أي قائد أنت؟" : "I am " + m.en + ". Which commander are you?";
        if (navigator.share) { navigator.share({ title: say, text: say, url: url }).catch(function () {}); return; }
        if (navigator.clipboard) navigator.clipboard.writeText(say + " " + url).then(function () { share.textContent = ""; share.append(two("Link copied", "نُسخ الرابط")); });
      });
      again.addEventListener("click", function () { got = []; out.hidden = true; ask.hidden = false; show(); ask.scrollIntoView({ block: "center" }); });
      acts.append(share, page); out.append(acts, again);
      window.scrollTo(0, 0);
      if (window.C96 && C96.gold) C96.gold(i);
    }
    show();
  }

  function versus() {
    var sides = all(".side"), rows = $(".faceoff"), link = $('link[rel="canonical"]'), base = link.href;
    function find(slug) { return men.filter(function (m) { return m.slug === slug; })[0]; }
    var ask = location.hash.slice(1).split("-vs-"), a = find(ask[0]) || find("baybars"), b = find(ask[1]);
    if (!b || b === a) b = men.filter(function (m) { return m !== a && m.ci !== a.ci && m.u[0]; })[0];
    var now = [a, b];
    function draw() {
      sides.forEach(function (s, i) {
        var m = now[i], img = $("img", s);
        $("select", s).value = m.slug; $("a", s).href = "commanders/" + m.slug + ".html";
        if (img.dataset.id !== m.id) { img.dataset.id = m.id; img.src = "img/commander/" + m.id + "_card.webp"; img.alt = m.en; s.classList.remove("in"); void s.offsetWidth; s.classList.add("in"); }
      });
      rows.textContent = "";
      [["Civilization", "الحضارة", function (m) { return m.c; }], ["Weapon", "السلاح", function (m) { return m.w; }], ["Fights", "القتال", function (m) { return m.far ? ["From afar", "من بعيد"] : ["Up close", "عن قرب"]; }],
        ["Ultimate", "الضربة الخاصة", function (m) { return m.u; }], ["Known as", "لقبه", function (m) { return m.t; }], ["Story", "القصة", function (m) { return m.s; }]].forEach(function (r) {
        var x = r[2](now[0]), y = r[2](now[1]);
        if (!x[0] && !y[0]) return;
        var row = el("div", "vsrow" + (r[0] === "Story" ? " long" : ""));
        row.append(put("div", "", x[0] || "–", x[1] || "–"), put("b", "", r[0], r[1]), put("div", "", y[0] || "–", y[1] || "–")); rows.append(row);
      });
      var hash = "#" + now[0].slug + "-vs-" + now[1].slug;
      history.replaceState(null, "", location.pathname + location.search + hash); link.href = base.split("#")[0] + hash;   // what the share button sends
    }
    sides.forEach(function (s, i) { $("select", s).addEventListener("change", function () { var m = find(this.value); if (m === now[1 - i]) now[1 - i] = now[i]; now[i] = m; draw(); }); });
    function names() { all("option").forEach(function (o) { o.textContent = ar() ? o.dataset.ar : o.dataset.en; }); }
    names(); new MutationObserver(names).observe(document.documentElement, { attributes: true, attributeFilter: ["lang"] });
    draw();
  }

  document.addEventListener("DOMContentLoaded", function () {
    men = JSON.parse($("#men").textContent);
    if ($("#ask")) quiz();
    if ($(".versus")) versus();
  });
})();
