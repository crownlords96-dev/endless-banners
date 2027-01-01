"use strict";
// Crown 96 website: the best players of the Arena's running competition, read from the Arena server.
(function () {
  var box = document.getElementById("champs"), note = document.getElementById("champs_note"), data = null, state = "wait";
  if (!box) return;
  var T = { en: { wait: "Asking the Arena for the table. It can take a minute when nobody has played for a while.", none: "No duels yet in this competition. The first place is free: win one duel and it is yours.",
                  fail: "The Arena does not answer right now. Try again in a few minutes.", pts: "points", wl: "# won, @ lost" },
            ar: { wait: "نطلب الجدول من الساحة. قد يستغرق ذلك دقيقة إن لم يلعب أحد منذ فترة.", none: "لا مبارزات بعد في هذه المنافسة. المركز الأول خالٍ: اربح مبارزة واحدة ويصبح لك.",
                  fail: "الساحة لا ترد الآن. حاول مرة أخرى بعد دقائق.", pts: "نقطة", wl: "فوز #، خسارة @" } };
  function w(k) { return (T[window.C96 ? C96.lang() : "en"] || T.en)[k]; }
  function el(tag, cls, txt) { var e = document.createElement(tag); if (cls) e.className = cls; if (txt != null) e.textContent = txt; return e; }
  function draw() {
    box.textContent = "";
    note.hidden = state === "ok"; note.textContent = state === "ok" ? "" : w(state);
    if (state !== "ok") return;
    data.rows.forEach(function (r) {
      var li = el("li", r.place < 4 ? "p" + r.place : "");
      li.appendChild(el("b", "place", r.place));
      var d = el("div"); var n = el("h3"); n.appendChild(el("bdi", "", r.name)); d.appendChild(n); var t = el("small", "", r.tier); t.dir = "ltr"; d.appendChild(t); li.appendChild(d);
      var s = el("div", "score"); s.appendChild(el("b", "", r.pts + " " + w("pts"))); s.appendChild(el("small", "", w("wl").replace("#", r.w).replace("@", r.l))); li.appendChild(s);
      box.appendChild(li);
    });
  }
  function load() {
    fetch(box.dataset.from, { cache: "no-store" }).then(function (r) { if (!r.ok) throw 0; return r.json(); })
      .then(function (j) { data = j; state = j.rows && j.rows.length ? "ok" : "none"; draw(); })
      .catch(function () { if (!data) { state = "fail"; draw(); } });
  }
  document.addEventListener("c96lang", draw);
  load(); setInterval(function () { if (!document.hidden) load(); }, 60000);
})();
