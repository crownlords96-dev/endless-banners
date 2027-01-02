"use strict";
// Crown 96 website: when each event of the game runs. The same rules as the game and its server
// (server/arena_server.js, scripts/wheel.gd, scripts/archery.gd); server/test_site.js checks them.
// The weekend events start at midnight in Muscat for everyone; the wheel and the range follow the
// player's own calendar, as in the game.
(function () {
  var H = 3600000, D = 24 * H, W = 7 * D;
  var R = { WEEKEND: Date.UTC(2026, 11, 24, 20), KINDS: ["boss", "civ"], LAST: 2 * D,
    COMP: Date.UTC(2026, 11, 16, 20), COMP_LEN: 6 * D, WHEEL_DAY0: 20819,
    TURN: ["arabia", "japan", "ottomans", "china", "spain", "korea", "byzantium", "sparta", "egypt", "scotland"] };
  function days(now, wanted, len) {   // the run of `len` days starting on weekday `wanted`, by the local calendar
    var d = new Date(now), back = (d.getDay() - wanted + 7) % 7;
    var at = new Date(d.getFullYear(), d.getMonth(), d.getDate() - back), to = new Date(d.getFullYear(), d.getMonth(), d.getDate() - back + len);
    if (now >= +to) { at.setDate(at.getDate() + 7); to.setDate(to.getDate() + 7); }
    return { from: +at, to: +to };
  }
  function weekend(now, kind) {
    for (var w = Math.floor((now - R.WEEKEND) / W); ; w++) {
      var from = R.WEEKEND + w * W;
      if (R.KINDS[((w % 2) + 2) % 2] === kind && now < from + R.LAST) return { from: from, to: from + R.LAST };
    }
  }
  function wheelCiv(from) {
    var d = new Date(from), day = Math.round(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / D), n = R.TURN.length;
    return R.TURN[(((day - R.WHEEL_DAY0) / 7) % n + n) % n];
  }
  function when(id, now) {
    if (id === "range") return days(now, 2, 2);
    if (id === "wheel") { var r = days(now, 5, 1); r.civ = wheelCiv(r.from); return r; }
    if (id === "comp") { var s = Math.floor((now - R.COMP) / R.COMP_LEN); return { from: R.COMP + s * R.COMP_LEN, to: R.COMP + (s + 1) * R.COMP_LEN }; }
    return weekend(now, id);
  }
  function span(ms) {
    var s = Math.max(0, Math.floor(ms / 1000)), p = function (v) { return String(v).padStart(2, "0"); };
    var d = Math.floor(s / 86400), t = p(Math.floor(s / 3600) % 24) + ":" + p(Math.floor(s / 60) % 60) + ":" + p(s % 60);
    return { d: d, t: t };
  }
  if (typeof document === "undefined") { globalThis.C96Events = { when: when, rules: R }; return; }
  window.C96Events = { when: when, rules: R };

  var W2 = { en: { on: "Open now", ends: "Ends in", starts: "Opens in", d: "d", next: "Next event", now: "On now" },
             ar: { on: "مفتوح الآن", ends: "ينتهي بعد", starts: "يفتح بعد", d: "يوم", next: "الحدث القادم", now: "يجري الآن" } };
  function w(k) { return (W2[window.C96 ? C96.lang() : "en"] || W2.en)[k]; }
  function left(el, r, now) {
    var on = now >= r.from, s = span((on ? r.to : r.from) - now);
    el.textContent = "";
    el.appendChild(document.createTextNode((on ? w("ends") : w("starts")) + " "));
    var b = document.createElement("b"); b.textContent = (s.d ? s.d + " " + w("d") + " " : "") ; if (s.d) el.appendChild(b);
    var t = document.createElement("b"); t.dir = "ltr"; t.textContent = s.t; el.appendChild(t);
  }
  function date(ms, opt) { return new Intl.DateTimeFormat((window.C96 && C96.lang() === "ar") ? "ar-u-nu-latn" : "en-GB", opt).format(ms); }
  var shown = "";
  function tick() {
    var now = Date.now(), key = (window.C96 ? C96.lang() : "");
    var cards = Array.prototype.slice.call(document.querySelectorAll("[data-ev]"));
    cards.forEach(function (c) {
      var r = when(c.dataset.ev, now), on = now >= r.from;
      c.r = r; key += c.dataset.ev + r.from + on;
      c.classList.toggle("on", on);
      var l = c.querySelector(".left"); if (l) left(l, r, now);
    });
    // the banner: what runs now and ends first, or else what opens next
    var b = document.getElementById("nextev");
    if (b) {
      var all = ["boss", "civ", "wheel", "range"].map(function (i) { return { i: i, r: when(i, now) }; });
      all.sort(function (x, y) { var a = now >= x.r.from, z = now >= y.r.from; return a !== z ? (a ? -1 : 1) : a ? x.r.to - y.r.to : x.r.from - y.r.from; });
      var n = all[0];
      b.hidden = false; b.style.backgroundImage = 'linear-gradient(90deg, #441335f0 20%, #44133580), url("img/ev/' + n.i + '.webp")';
      b.querySelectorAll("[data-name]").forEach(function (x) { x.hidden = x.dataset.name !== n.i; });
      b.querySelector("small").textContent = w(now >= n.r.from ? "now" : "next");
      left(b.querySelector(".left"), n.r, now);
    }
    if (key === shown) return;      // the rest changes only with the day, or with the language
    shown = key;
    cards.forEach(function (c) {
      var r = c.r, a = c.querySelector(".when"), s = c.querySelector(".state");
      if (s) s.textContent = now >= r.from ? w("on") : date(r.from, { weekday: "long", day: "numeric", month: "long" });
      if (a) a.textContent = date(r.from, { weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" }) + " – " +
        date(r.to, { weekday: "short", day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
      c.querySelectorAll("[data-wheelciv]").forEach(function (x) { x.hidden = x.dataset.wheelciv !== r.civ; });
    });
    var list = document.getElementById("evlist");
    if (list) cards.filter(function (c) { return c.parentNode === list; })
      .sort(function (x, y) { var a = now >= x.r.from, z = now >= y.r.from; return a !== z ? (a ? -1 : 1) : a ? x.r.to - y.r.to : x.r.from - y.r.from; })
      .forEach(function (c) { list.appendChild(c); });
    // the coming seven days, one box a day
    var week = document.getElementById("evweek");
    if (week) {
      week.textContent = "";
      for (var i = 0; i < 7; i++) {
        var d0 = new Date(now); d0 = new Date(d0.getFullYear(), d0.getMonth(), d0.getDate() + i); var noon = +d0 + 12 * H;
        var li = document.createElement("li"); if (!i) li.className = "today";
        var h = document.createElement("b"); h.textContent = date(noon, { weekday: "short", day: "numeric" }); li.appendChild(h);
        ["boss", "civ", "wheel", "range"].forEach(function (id) {
          var r = when(id, noon);
          if (noon < r.from) return;
          var nm = list && list.querySelector('[data-ev="' + id + '"] h2');
          var t = document.createElement("span"); t.className = "ev-" + id; t.innerHTML = nm ? nm.innerHTML : id; li.appendChild(t);
        });
        week.appendChild(li);
      }
    }
  }
  document.addEventListener("DOMContentLoaded", function () { tick(); setInterval(tick, 1000); });
  document.addEventListener("c96lang", tick);
})();
