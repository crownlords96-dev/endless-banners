"use strict";
// Crown 96 website: language switch for pages written with .l-en / .l-ar blocks.
(function () {
  var lang = localStorage.getItem("c96_lang") || ((navigator.language || "").indexOf("ar") === 0 ? "ar" : "en");
  function paint() {
    document.documentElement.lang = lang;
    document.documentElement.dir = lang === "ar" ? "rtl" : "ltr";
    document.querySelectorAll(".l-en").forEach(function (el) { el.hidden = lang !== "en"; });
    document.querySelectorAll(".l-ar").forEach(function (el) { el.hidden = lang !== "ar"; });
    var b = document.getElementById("lang");
    if (b) b.textContent = lang === "ar" ? "English" : "العربية";
    var t = document.querySelector("title[data-ar]");
    if (t) { if (!t.dataset.en) t.dataset.en = t.textContent; t.textContent = lang === "ar" ? t.dataset.ar : t.dataset.en; }
    document.dispatchEvent(new CustomEvent("c96lang", { detail: lang }));
  }
  window.C96 = { lang: function () { return lang; } };
  document.addEventListener("DOMContentLoaded", function () {
    var b = document.getElementById("lang");
    if (b) b.addEventListener("click", function () { lang = lang === "ar" ? "en" : "ar"; localStorage.setItem("c96_lang", lang); paint(); });
    paint();
  });
})();
