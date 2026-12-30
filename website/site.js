"use strict";
// Crown 96 website: language menu for pages written with .l-en / .l-ar blocks.
// More languages: add them to LANGS and add .l-<code> blocks to the pages.
(function () {
  var LANGS = [["en", "English"], ["ar", "العربية"]];
  var RTL = { ar: 1 };
  var codes = LANGS.map(function (l) { return l[0]; });
  var saved = localStorage.getItem("c96_lang");
  var nav = (navigator.language || "en").slice(0, 2);
  var lang = codes.indexOf(saved) >= 0 ? saved : (codes.indexOf(nav) >= 0 ? nav : "en");
  function paint() {
    document.documentElement.lang = lang;
    document.documentElement.dir = RTL[lang] ? "rtl" : "ltr";
    codes.forEach(function (c) {
      document.querySelectorAll(".l-" + c).forEach(function (el) { el.hidden = c !== lang; });
    });
    var t = document.querySelector("title[data-ar]");
    if (t) { if (!t.dataset.en) t.dataset.en = t.textContent; t.textContent = lang === "ar" ? t.dataset.ar : t.dataset.en; }
    var m = document.getElementById("langmenu");
    if (m) m.querySelectorAll("button").forEach(function (b) { b.setAttribute("aria-checked", String(b.dataset.l === lang)); });
    document.dispatchEvent(new CustomEvent("c96lang", { detail: lang }));
  }
  // The old CrownBot site on this domain left a service worker in some browsers that holds pages
  // forever. Remove any worker and its caches, then reload once.
  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.getRegistrations().then(function (rs) {
      if (!rs.length) return;
      Promise.all(rs.map(function (r) { return r.unregister(); })).then(function () {
        return window.caches ? caches.keys().then(function (ks) { return Promise.all(ks.map(function (k) { return caches.delete(k); })); }) : 0;
      }).then(function () {
        if (!sessionStorage.getItem("c96_sw_gone")) { sessionStorage.setItem("c96_sw_gone", "1"); location.reload(); }
      });
    }).catch(function () {});
  }
  window.C96 = { lang: function () { return lang; } };
  document.addEventListener("DOMContentLoaded", function () {
    var b = document.getElementById("lang");
    if (b) {
      b.innerHTML = '<svg viewBox="0 0 24 24" width="20" height="20" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="1.8" d="M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zm-9 9h18M12 3c2.5 2.6 3.8 5.6 3.8 9s-1.3 6.4-3.8 9c-2.5-2.6-3.8-5.6-3.8-9S9.5 5.6 12 3z"/></svg>';
      b.setAttribute("aria-label", "Language / اللغة");
      b.setAttribute("aria-haspopup", "true");
      b.setAttribute("aria-expanded", "false");
      var m = document.createElement("div");
      m.id = "langmenu"; m.className = "langmenu"; m.hidden = true; m.setAttribute("role", "menu");
      LANGS.forEach(function (l) {
        var it = document.createElement("button");
        it.type = "button"; it.dataset.l = l[0]; it.textContent = l[1]; it.setAttribute("role", "menuitemradio");
        it.addEventListener("click", function () { lang = l[0]; localStorage.setItem("c96_lang", lang); m.hidden = true; b.setAttribute("aria-expanded", "false"); paint(); });
        m.appendChild(it);
      });
      b.parentNode.insertBefore(m, b.nextSibling);
      b.addEventListener("click", function (e) { e.stopPropagation(); m.hidden = !m.hidden; b.setAttribute("aria-expanded", String(!m.hidden)); });
      document.addEventListener("click", function () { m.hidden = true; b.setAttribute("aria-expanded", "false"); });
    }
    paint();
  });
})();
