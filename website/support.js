"use strict";
// Crown 96 support page: send a ticket, see your tickets and the team's answers, reply.
// Signed-in players (account.html) use their account; others get a guest account kept
// in this browser, so they can come back to their tickets here.
(function () {
  var $ = function (id) { return document.getElementById(id); };
  var W = {
    en: { need: "Please write a subject and a message.", bad_email: "This email address does not look right.", wait: "Sending...",
          sent: "Thank you! Your ticket is sent. Our answer will appear below.", slow: "Please wait a minute before sending another ticket.",
          fail: "Could not send. Check the internet and try again.", open: "Open", answered: "Answered", closed: "Closed",
          you: "You", team: "Crown 96 team", reply: "Reply", send: "SEND REPLY", none: "No tickets yet." },
    ar: { need: "اكتب الموضوع والرسالة من فضلك.", bad_email: "يبدو أن البريد الإلكتروني غير صحيح.", wait: "جارٍ الإرسال...",
          sent: "شكراً لك! أُرسلت تذكرتك، وسيظهر ردنا في الأسفل.", slow: "انتظر دقيقة قبل إرسال تذكرة أخرى من فضلك.",
          fail: "تعذّر الإرسال. تأكد من الإنترنت وحاول مرة أخرى.", open: "مفتوحة", answered: "تم الرد", closed: "مغلقة",
          you: "أنت", team: "فريق Crown 96", reply: "رد", send: "إرسال الرد", none: "لا توجد تذاكر بعد." }
  };
  function w(k) { return (W[C96.lang()] || W.en)[k]; }
  function el(tag, cls, txt) { var e = document.createElement(tag); if (cls) e.className = cls; if (txt != null) e.textContent = txt; return e; }
  function note(id, k, good) { var n = $(id); n.textContent = k ? w(k) : ""; n.className = "note" + (k ? (good ? " good" : " bad") : ""); }
  function when(d) { return d instanceof Date ? d.toLocaleString(C96.lang() === "ar" ? "ar" : "en", { dateStyle: "medium", timeStyle: "short" }) : ""; }
  var s = FB.session();
  var mine = [];

  if (s && s.email) $("t_email").value = s.email;

  async function list() {
    if (!s) return;
    try { mine = await FB.query(s, "", "tickets", { where: ["uid", "EQUAL", s.uid], limit: 30 }); } catch (e) { return; }
    mine.sort(function (a, b) { return b.updated - a.updated; });
    draw();
  }
  function draw() {
    $("mine").hidden = !s;
    var box = $("tlist"); box.textContent = "";
    if (!mine.length) { box.appendChild(el("p", "small", w("none"))); return; }
    mine.forEach(function (t) {
      var d = el("details", "tk"); var sm = el("summary");
      sm.appendChild(el("span", "", t.subject)); sm.appendChild(el("span", "st " + t.status, w(t.status) || t.status));
      d.appendChild(sm);
      var m = el("div", "msg"); m.appendChild(el("small", "", w("you") + " · " + when(t.t))); m.appendChild(document.createTextNode(t.body)); d.appendChild(m);
      var thread = el("div"); d.appendChild(thread);
      d.addEventListener("toggle", function () { if (d.open && !d.loaded) { d.loaded = true; replies(t, thread, d); } });
      box.appendChild(d);
    });
  }
  async function replies(t, box, d) {
    var rs = [];
    try { rs = await FB.query(s, "tickets/" + t._id, "replies", { order: ["t", "ASCENDING"], limit: 100 }); } catch (e) { rs = []; }
    rs.forEach(function (r) {
      var m = el("div", "msg" + (r.from === "team" ? " team" : ""));
      m.appendChild(el("small", "", (r.from === "team" ? w("team") : w("you")) + " · " + when(r.t)));
      m.appendChild(document.createTextNode(r.body)); box.appendChild(m);
    });
    if (t.status === "closed") return;
    var ta = el("textarea"); ta.maxLength = 3000; ta.setAttribute("aria-label", w("reply")); ta.style.marginTop = "10px";
    var b = el("button", "btn", w("send")); b.type = "button";
    var n = el("p", "note");
    b.addEventListener("click", async function () {
      var body = ta.value.trim(); if (!body) return;
      b.disabled = true;
      try {
        await FB.commit(s, [
          { path: "tickets/" + t._id + "/replies/" + FB.id(), data: { from: "player", body: body }, serverTime: ["t"], create: true },
          { path: "tickets/" + t._id, data: { status: "open", last: "player" }, mask: ["status", "last"], serverTime: ["updated"] }
        ]);
        d.loaded = false; box.textContent = ""; d.open = false; list();
      } catch (e) { n.className = "note bad"; n.textContent = w("fail"); }
      b.disabled = false;
    });
    box.appendChild(ta); box.appendChild(b); box.appendChild(n);
  }

  $("tform").addEventListener("submit", async function (e) {
    e.preventDefault();
    var email = $("t_email").value.trim(), subject = $("t_subject").value.trim(), body = $("t_body").value.trim();
    if (!subject || !body) return note("t_note", "need");
    if (email && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return note("t_note", "bad_email");
    note("t_note", "wait", true); $("t_send").disabled = true;
    try {
      if (!s) s = await FB.guest();
      await FB.commit(s, [
        { path: "trate/" + s.uid, data: {}, serverTime: ["last"] },
        { path: "tickets/" + FB.id(), create: true, serverTime: ["t", "updated"],
          data: { uid: s.uid, email: email, cat: $("t_cat").value, subject: subject, body: body, lang: C96.lang() === "ar" ? "ar" : "en", status: "open", last: "player" } }
      ]);
      $("t_subject").value = ""; $("t_body").value = "";
      note("t_note", "sent", true); list();
    } catch (err) {
      note("t_note", err && err.status === 403 ? "slow" : "fail");
    }
    $("t_send").disabled = false;
  });
  document.addEventListener("c96lang", draw);
  list();
})();
