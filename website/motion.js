"use strict";
// Crown 96 website: motion. Everything here is decoration: without this file, or when the visitor's
// device asks for less motion, the pages look the same and stand still. Styles: "Motion" in site.css.
(function () {
  var root = document.documentElement;
  if (!window.matchMedia || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  root.classList.add("mo");
  var mouse = matchMedia("(hover: hover) and (pointer: fine)").matches;
  function all(sel, from) { return Array.prototype.slice.call((from || document).querySelectorAll(sel)); }

  // Headings and cards rise into place the first time they are seen. Cards of one row follow each other.
  function reveal() {
    if (!("IntersectionObserver" in window)) return;
    var rows = ".grid.slide, .civs, .shots, .men";
    var io = new IntersectionObserver(function (seen) {
      seen.forEach(function (e) {
        if (!e.isIntersecting) return;
        io.unobserve(e.target);
        (e.target.matches(rows) ? all(":scope > *", e.target) : [e.target]).forEach(function (x, i) {
          x.style.animationDelay = Math.min(i * 70, 630) + "ms";
          x.classList.add("go");
          x.addEventListener("animationend", function done(ev) {
            if (ev.target !== x) return;
            x.removeEventListener("animationend", done);
            x.classList.remove("wait", "go"); x.style.animationDelay = "";
          });
        });
      });
    }, { rootMargin: "0px 0px -8% 0px", threshold: 0.05 });
    // What is already on the screen when the page opens does not hide first.
    all(rows + ", .sec > h2, .sec > .lead, .upd, .band, .featured, .evs > .ev").forEach(function (el) {
      if (el.getBoundingClientRect().top < innerHeight * 0.9) return;
      (el.matches(rows) ? all(":scope > *", el) : [el]).forEach(function (x) { x.classList.add("wait"); });
      io.observe(el);
    });
  }

  // Hero: the picture answers the scroll and the mouse, and sparks fly over it.
  function hero() {
    var h = document.querySelector(".hero.big"), pic = h && h.querySelector(".pic");
    if (!pic) return;
    var sx = 0, sy = 0, asked = false, seen = true;
    function put() { asked = false; pic.style.setProperty("--mx", sx.toFixed(1) + "px"); pic.style.setProperty("--my", (sy + Math.min(scrollY, 700) * 0.07).toFixed(1) + "px"); }
    function ask() { if (!asked) { asked = true; requestAnimationFrame(put); } }
    addEventListener("scroll", ask, { passive: true });
    if (mouse) {
      h.addEventListener("pointermove", function (e) {
        var r = h.getBoundingClientRect();
        sx = ((e.clientX - r.left) / r.width - 0.5) * -18; sy = ((e.clientY - r.top) / r.height - 0.5) * -12; ask();
      });
      h.addEventListener("pointerleave", function () { sx = sy = 0; ask(); });
    }
    var c = document.createElement("canvas"), g = c.getContext("2d"), P = [], run = 0, last = 0;
    if (!g) return;
    c.className = "sparks"; c.setAttribute("aria-hidden", "true"); pic.appendChild(c);
    function size() { c.width = pic.clientWidth; c.height = pic.clientHeight; }
    function born(p, any) {
      p.x = Math.random() * c.width; p.y = any ? Math.random() * c.height : c.height + 6;
      p.r = 1 + Math.random() * 2.2; p.v = 16 + Math.random() * 34; p.s = Math.random() * 6.28; p.w = 8 + Math.random() * 16; return p;
    }
    size(); addEventListener("resize", size);
    for (var i = 0; i < (innerWidth < 641 ? 22 : 44); i++) P.push(born({}, true));
    function frame(t) {
      run = requestAnimationFrame(frame);
      if (t - last < 30) return;
      var d = Math.min((t - last) / 1000, 0.1); last = t;
      g.clearRect(0, 0, c.width, c.height);
      P.forEach(function (p) {
        p.y -= p.v * d; p.s += d * 1.6; p.x += Math.sin(p.s) * p.w * d;
        if (p.y < -6) born(p);
        var a = Math.min(1, p.y / (c.height * 0.55)) * (0.55 + 0.45 * Math.sin(p.s * 2.3));
        g.globalAlpha = a * 0.25; g.fillStyle = "#ff9a3c"; g.beginPath(); g.arc(p.x, p.y, p.r * 3, 0, 6.3); g.fill();
        g.globalAlpha = a; g.fillStyle = "#ffe3a0"; g.beginPath(); g.arc(p.x, p.y, p.r, 0, 6.3); g.fill();
      });
    }
    // Nothing is drawn while the hero is out of sight or the tab is hidden.
    function turn() { var on = seen && !document.hidden; if (on && !run) { last = performance.now(); run = requestAnimationFrame(frame); } else if (!on && run) { cancelAnimationFrame(run); run = 0; } }
    document.addEventListener("visibilitychange", turn);
    if ("IntersectionObserver" in window) new IntersectionObserver(function (e) { seen = e[e.length - 1].isIntersecting; turn(); }).observe(h);
    turn();
  }

  // Civilization cards lean towards the mouse.
  function lean() {
    if (!mouse) return;
    all(".civ").forEach(function (b) {
      b.addEventListener("pointermove", function (e) {
        var r = b.getBoundingClientRect(), x = (e.clientX - r.left) / r.width, y = (e.clientY - r.top) / r.height;
        b.style.setProperty("--ry", ((x - 0.5) * 14).toFixed(1) + "deg"); b.style.setProperty("--rx", ((0.5 - y) * 10).toFixed(1) + "deg");
        b.style.setProperty("--gx", (x * 100).toFixed(0) + "%"); b.style.setProperty("--gy", (y * 100).toFixed(0) + "%");
      });
      b.addEventListener("pointerleave", function () { b.style.setProperty("--rx", "0deg"); b.style.setProperty("--ry", "0deg"); });
    });
  }
  document.addEventListener("DOMContentLoaded", function () { reveal(); hero(); lean(); });
})();
