"use strict";
// Crown 96 website: the parts that use a library from vendor/ (see vendor/README.md). A library loads
// only on the page that needs it, when its part comes near. Without this file every page still works.
(function () {
  var here = (document.currentScript || {}).src || "";
  var V = here.replace(/[^/]*$/, "") + "vendor/";
  var calm = !window.matchMedia || matchMedia("(prefers-reduced-motion: reduce)").matches;
  var mouse = window.matchMedia && matchMedia("(hover: hover) and (pointer: fine)").matches;
  var got = {};
  function all(sel, from) { return Array.prototype.slice.call((from || document).querySelectorAll(sel)); }
  function script(name, module) {
    return got[name] || (got[name] = new Promise(function (ok, no) {
      var s = document.createElement("script"); s.src = V + name; if (module) s.type = "module";
      s.onload = ok; s.onerror = function () { delete got[name]; s.remove(); no(new Error(name)); }; document.head.appendChild(s);
    }));
  }
  function style(name) { if (got[name]) return; got[name] = 1; var l = document.createElement("link"); l.rel = "stylesheet"; l.href = V + name; document.head.appendChild(l); }
  function near(el, far, go) {
    if (!("IntersectionObserver" in window)) { go(); return; }
    var io = new IntersectionObserver(function (e) { if (e.some(function (x) { return x.isIntersecting; })) { io.disconnect(); go(); } }, { rootMargin: far + "px" });
    io.observe(el);
  }

  // Home: the civilizations come one after another while the visitor scrolls (GSAP).
  function journey() {
    var j = document.querySelector(".journey");
    if (!j || calm) return;
    var lands = all(".land", j), dots = all(".dots i", j);
    function pics(n) { for (var i = 0; i <= Math.min(n, lands.length - 1); i++) all("img[data-src]", lands[i]).forEach(function (im) { im.src = im.dataset.src; im.removeAttribute("data-src"); }); }
    all("[data-open]", j).forEach(function (b) { b.addEventListener("click", function () { var c = document.querySelector('[data-civ="' + b.dataset.open + '"]'); if (c) c.click(); }); });
    near(j, 450, function () {
      pics(1);
      script("gsap.min.js").then(function () { return script("ScrollTrigger.min.js"); }).then(function () {
        var gsap = window.gsap, now = -1;
        gsap.registerPlugin(window.ScrollTrigger);
        window.ScrollTrigger.config({ ignoreMobileResize: true });
        function at(n) {
          if (n === now) return;
          now = n; pics(n + 2);
          lands.forEach(function (l, i) { l.inert = i !== n; }); dots.forEach(function (d, i) { d.className = i === n ? "on" : ""; });
        }
        var t = gsap.timeline({ defaults: { ease: "none" }, scrollTrigger: { trigger: j, start: "top top", end: "bottom bottom", scrub: 0.5, invalidateOnRefresh: true } });
        lands.forEach(function (l, i) {
          var city = l.querySelector(".city"), man = l.querySelector(".man"), say = l.querySelector(".say"), side = document.documentElement.dir === "rtl" ? -1 : 1;
          if (i) {
            t.fromTo(l, { autoAlpha: 0 }, { autoAlpha: 1, duration: 0.3 }, i - 0.3);
            t.fromTo(man, { xPercent: 26 * side, yPercent: 5 }, { xPercent: 0, yPercent: 0, duration: 0.42, ease: "power2.out" }, i - 0.3);
            t.fromTo(say, { y: 46, autoAlpha: 0 }, { y: 0, autoAlpha: 1, duration: 0.3, ease: "power1.out" }, i - 0.16);
          }
          t.fromTo(city, { scale: 1.16 }, { scale: 1.02, duration: 1.3 }, Math.max(0, i - 0.3));
          if (i < lands.length - 1) {
            t.to(say, { y: -40, autoAlpha: 0, duration: 0.16 }, i + 0.68);
            t.to(man, { xPercent: -30 * side, autoAlpha: 0, duration: 0.24 }, i + 0.7);
            t.set(l, { autoAlpha: 0 }, i + 1.01);
          }
        });
        t.to({}, { duration: 0.35 });
        t.eventCallback("onUpdate", function () { at(Math.max(0, Math.min(lands.length - 1, Math.floor(t.time() + 0.15)))); });
        at(0); j.classList.add("on");
        window.addEventListener("load", function () { window.ScrollTrigger.refresh(); });
      }).catch(function () { j.style.display = "none"; });
    });
  }

  // Home: the warrior of a civilization card stands out from his land. With a mouse the card leans (Atropos);
  // on a phone the layers part while the row slides under the finger.
  function depth() {
    var row = document.querySelector(".civs");
    if (!row || calm) return;
    if (mouse) {
      near(row, 300, function () {
        style("atropos.min.css");
        script("atropos.min.js").then(function () {
          all(".civ", row).forEach(function (c) { window.Atropos({ el: c, activeOffset: 26, shadow: false, highlight: true, rotateXMax: 10, rotateYMax: 13, rotateTouch: false }); });
          row.classList.add("deep");
        }).catch(function () {});
      });
      return;
    }
    var asked = false, cards = all(".civ", row);
    function put() {
      asked = false;
      var w = innerWidth;
      cards.forEach(function (c) {
        var r = c.getBoundingClientRect();
        if (r.right < -60 || r.left > w + 60) return;
        c.style.setProperty("--d", Math.max(-1, Math.min(1, (r.left + r.width / 2 - w / 2) / (w / 2))).toFixed(3));
      });
    }
    function ask() { if (!asked) { asked = true; requestAnimationFrame(put); } }
    row.addEventListener("scroll", ask, { passive: true }); addEventListener("resize", ask); row.classList.add("slid"); put();
  }

  // Home: the game pictures open large in the page (PhotoSwipe).
  function gallery() {
    var g = document.querySelector(".shots");
    if (!g || !("noModule" in HTMLScriptElement.prototype)) return;
    near(g, 500, function () {
      style("photoswipe.css");
      import(V + "photoswipe-lightbox.esm.min.js").then(function (m) {
        var ar = document.documentElement.lang === "ar";
        var box = new m.default({
          gallery: g, children: "a", pswpModule: function () { return import(V + "photoswipe.esm.min.js"); },
          bgOpacity: 0.94, showHideAnimationType: calm ? "none" : "zoom", wheelToZoom: true,
          closeTitle: ar ? "إغلاق" : "Close", zoomTitle: ar ? "تكبير" : "Zoom", arrowPrevTitle: ar ? "السابق" : "Previous", arrowNextTitle: ar ? "التالي" : "Next"
        });
        box.init(); g.dataset.ready = "1";
      }).catch(function () {});
    });
  }

  // A commander's page: he comes in 3D when the visitor asks for him (model-viewer).
  function turn() {
    var s = document.querySelector(".turn3d"), go = s && s.querySelector(".go3d");
    if (!go) return;
    go.addEventListener("click", function () {
      if (s.classList.contains("wait3d")) return;
      s.classList.remove("bad"); s.classList.add("wait3d");
      var bar = s.querySelector(".bar3d i"), mv, set;
      script("model-viewer.min.js", true).then(function () { return customElements.whenDefined("model-viewer"); }).then(function () {
        mv = document.createElement("model-viewer");
        set = { src: s.dataset.glb, alt: s.dataset.name, dir: "ltr", "camera-controls": "", "touch-action": "pan-y", autoplay: "", "animation-name": "idle", "shadow-intensity": "1.1", "shadow-softness": "0.8",
          "tone-mapping": "neutral", exposure: "1.1", "camera-orbit": "-18deg 80deg 4.1m", "camera-target": "0m 0.95m 0.1m", "min-camera-orbit": "auto 35deg 2m", "max-camera-orbit": "auto 92deg 5m",
          "field-of-view": "30deg", "disable-pan": "", "interaction-prompt": "none" };
        if (!calm) { set["auto-rotate"] = ""; set["auto-rotate-delay"] = "2500"; set["rotation-per-second"] = "16deg"; }
        Object.keys(set).forEach(function (k) { mv.setAttribute(k, set[k]); });
        return new Promise(function (ok, no) {
          mv.addEventListener("progress", function (e) { bar.style.width = Math.round(e.detail.totalProgress * 100) + "%"; });
          mv.addEventListener("load", ok); mv.addEventListener("error", no);
          s.querySelector(".stage3d").appendChild(mv);
        });
      }).then(function () {
        // Framed by his own height; a long spear asks for more room.
        var k = mv.getDimensions().y / 1.8;
        set["camera-orbit"] = "-18deg 80deg " + (4.1 * k).toFixed(2) + "m"; mv.cameraOrbit = set["camera-orbit"];
        mv.cameraTarget = "0m " + (0.95 * k).toFixed(2) + "m 0.1m"; mv.jumpCameraToGoal();
        s.classList.remove("wait3d"); s.classList.add("live3d");
        var moves = all("[data-move]", s);
        function play(name) {
          moves.forEach(function (b) { b.setAttribute("aria-pressed", String(b.dataset.move === name)); });
          mv.animationName = name; mv.currentTime = 0;
          if (name !== "idle") { mv.resetTurntableRotation(0); mv.cameraOrbit = set["camera-orbit"]; }
          mv.updateComplete.then(function () { mv.play({ repetitions: name === "idle" || name === "guard" || name === "walk" ? Infinity : 1 }); });
        }
        mv.addEventListener("finished", function () { play("idle"); });
        moves.forEach(function (b) { b.addEventListener("click", function () { play(b.dataset.move); }); });
      }).catch(function () { if (mv) mv.remove(); s.classList.remove("wait3d"); s.classList.add("bad"); });
    });
  }

  // Shop: gold flies when the daily gift is taken (canvas-confetti). shop.js calls it.
  (window.C96 = window.C96 || {}).gold = function (from) {
    if (calm) return Promise.resolve();
    return script("confetti.js").then(function () {
      var r = from && from.getBoundingClientRect(), o = r ? { x: (r.left + r.width / 2) / innerWidth, y: Math.max(0.1, Math.min(0.95, (r.top + r.height / 2) / innerHeight)) } : { y: 0.6 };
      var set = { origin: o, colors: ["#f2cf7a", "#ffe9a8", "#d9a441", "#b9822e", "#fff6d8"], disableForReducedMotion: true, zIndex: 90 };
      function burst(more) { window.confetti(Object.assign({}, set, more)); }
      burst({ particleCount: 70, spread: 75, startVelocity: 38, shapes: ["circle"], scalar: 1.15 });
      burst({ particleCount: 40, spread: 110, startVelocity: 30, shapes: ["star"], scalar: 1.3, decay: 0.92 });
      setTimeout(function () { burst({ particleCount: 45, spread: 130, startVelocity: 24, shapes: ["circle", "square"], scalar: 0.8, gravity: 0.7 }); }, 220);
    }).catch(function () {});
  };

  document.addEventListener("DOMContentLoaded", function () { journey(); depth(); gallery(); turn(); });
})();
