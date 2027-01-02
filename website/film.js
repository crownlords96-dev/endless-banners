"use strict";
// Crown 96 website: the short battle films (always without sound) and the share button.
// Films load only when they are about to be seen; on "save data" or "less motion" they wait for a tap.
(function () {
  var net = navigator.connection || {};
  var calm = !!net.saveData || /2g/.test(net.effectiveType || "") || (window.matchMedia && matchMedia("(prefers-reduced-motion: reduce)").matches);
  var phone = window.matchMedia && matchMedia("(max-width: 640px)").matches;
  // iPhones do not tell how fast the network is, so the pictures that have just arrived are the measure.
  // On a phone the hero's film comes only when they came at 250 KB a second or more.
  function quick() {
    var size = 0, from = Infinity, to = 0;
    (performance.getEntriesByType ? performance.getEntriesByType("resource") : []).forEach(function (r) {
      if (r.transferSize > 15000) { size += r.transferSize; from = Math.min(from, r.startTime); to = Math.max(to, r.responseEnd); }
    });
    return size / (to - from) >= 250; // bytes in a millisecond = KB in a second
  }
  function start(v) { if (!v.src) v.src = v.dataset.src; var p = v.play(); if (p) p.catch(function () { v.controls = true; }); }
  document.addEventListener("DOMContentLoaded", function () {
    // the home page's hero: the picture first, then the film over it, then the picture again
    var h = document.querySelector(".hero video");
    if (h && phone && h.dataset.phone) h.dataset.src = h.dataset.phone;
    if (h && !calm) {
      var see = true, rest = null, later = function (ms) { clearTimeout(rest); rest = setTimeout(function () { if (see && !document.hidden) start(h); else later(2000); }, ms); };
      h.addEventListener("playing", function () { h.classList.add("on"); });
      h.addEventListener("ended", function () { h.classList.remove("on"); later(7000); });
      if ("IntersectionObserver" in window) new IntersectionObserver(function (e) {
        see = e[e.length - 1].isIntersecting;
        if (!see && !h.paused) h.pause(); else if (see && h.src && h.paused && !h.ended) start(h);
      }).observe(h);
      var go = function () { if (!phone || quick()) later(3000); };
      if (document.readyState === "complete") go(); else window.addEventListener("load", go);
    }
    document.querySelectorAll("video.film").forEach(function (v) {
      if (calm || !("IntersectionObserver" in window)) { v.src = v.dataset.src; v.controls = true; return; }
      new IntersectionObserver(function (e) { if (e[e.length - 1].isIntersecting) start(v); else if (!v.paused) v.pause(); }, { rootMargin: "120px" }).observe(v);
    });
    document.querySelectorAll("button.share").forEach(function (b) {
      b.addEventListener("click", function () {
        var url = (document.querySelector('link[rel="canonical"]') || location).href;
        if (navigator.share) { navigator.share({ title: document.title, url: url }).catch(function () {}); return; }
        if (navigator.clipboard) navigator.clipboard.writeText(url).then(function () { b.classList.add("copied"); setTimeout(function () { b.classList.remove("copied"); }, 2200); });
      });
    });
  });
})();
