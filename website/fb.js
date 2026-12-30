"use strict";
// Crown 96 website: Firebase Auth + Firestore over REST, shared by support.html and admin.html.
// Same project as the game; KEY only names the project, the rules decide what is allowed.
(function () {
  var KEY = "AIzaSyC-TkZqr3jZEiDrOIgJZz32mDf4QyXx7PY";
  var PROJECT = "crown96-88dc3";
  var AUTH = "https://identitytoolkit.googleapis.com";
  var TOKEN = "https://securetoken.googleapis.com";
  var STORE = "https://firestore.googleapis.com";
  if (["localhost", "127.0.0.1"].indexOf(location.hostname) >= 0 && new URLSearchParams(location.search).has("emu")) {
    PROJECT = "demo-crown96";
    AUTH = "http://127.0.0.1:9099/identitytoolkit.googleapis.com";
    TOKEN = "http://127.0.0.1:9099/securetoken.googleapis.com";
    STORE = "http://127.0.0.1:8080";
  }
  var DOCS = STORE + "/v1/projects/" + PROJECT + "/databases/(default)/documents";

  function load(k, store) { try { return JSON.parse(store.getItem(k) || "null"); } catch (e) { return null; } }
  // the signed-in account from account.html (this tab), else a guest saved in this browser
  function session() { return load("c96_me", sessionStorage) || load("c96_guest", localStorage); }

  async function fresh(s) {
    if (!s) return null;
    if (s.exp && Date.now() < s.exp - 60000) return s;
    if (!s.refresh) return s;   // older sign-in without a refresh token: use it as it is
    var r = await fetch(TOKEN + "/v1/token?key=" + KEY, { method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: "grant_type=refresh_token&refresh_token=" + encodeURIComponent(s.refresh) });
    if (!r.ok) return null;
    var d = await r.json();
    s.token = d.id_token; s.refresh = d.refresh_token; s.exp = Date.now() + Number(d.expires_in) * 1000;
    if (s.guest) localStorage.setItem("c96_guest", JSON.stringify(s)); else sessionStorage.setItem("c96_me", JSON.stringify(s));
    return s;
  }

  async function guest() {
    var r = await fetch(AUTH + "/v1/accounts:signUp?key=" + KEY, { method: "POST",
      headers: { "Content-Type": "application/json" }, body: JSON.stringify({ returnSecureToken: true }) });
    if (!r.ok) throw new Error("guest");
    var d = await r.json();
    var s = { guest: true, uid: d.localId, token: d.idToken, refresh: d.refreshToken, exp: Date.now() + Number(d.expiresIn) * 1000, email: "" };
    localStorage.setItem("c96_guest", JSON.stringify(s));
    return s;
  }

  // Firestore values <-> plain JS
  function enc(v) {
    if (v === null || v === undefined) return { nullValue: null };
    if (v instanceof Date) return { timestampValue: v.toISOString() };
    if (typeof v === "boolean") return { booleanValue: v };
    if (typeof v === "number") return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
    if (Array.isArray(v)) return { arrayValue: { values: v.map(enc) } };
    if (typeof v === "object") { var f = {}; Object.keys(v).forEach(function (k) { f[k] = enc(v[k]); }); return { mapValue: { fields: f } }; }
    return { stringValue: String(v) };
  }
  function dec(v) {
    if (!v) return null;
    if ("stringValue" in v) return v.stringValue;
    if ("integerValue" in v) return Number(v.integerValue);
    if ("doubleValue" in v) return v.doubleValue;
    if ("booleanValue" in v) return v.booleanValue;
    if ("timestampValue" in v) return new Date(v.timestampValue);
    if ("nullValue" in v) return null;
    if ("arrayValue" in v) return (v.arrayValue.values || []).map(dec);
    if ("mapValue" in v) return fields(v.mapValue.fields || {});
    return null;
  }
  function fields(f) { var o = {}; Object.keys(f || {}).forEach(function (k) { o[k] = dec(f[k]); }); return o; }
  function doc(d) { var o = fields(d.fields); o._id = d.name.split("/").pop(); o._path = d.name.split("/documents/")[1]; return o; }

  async function req(s, method, url, body) {
    s = await fresh(s);
    var h = { "Content-Type": "application/json" };
    if (s && s.token) h.Authorization = "Bearer " + s.token;
    var r = await fetch(url, { method: method, headers: h, body: body ? JSON.stringify(body) : undefined });
    var j = null; try { j = await r.json(); } catch (e) { j = null; }
    return { ok: r.ok, status: r.status, data: j };
  }

  window.FB = {
    session: session, fresh: fresh, guest: guest, docs: DOCS, doc: doc,
    get: async function (s, path) { var r = await req(s, "GET", DOCS + "/" + path); return r.ok ? doc(r.data) : (r.status === 404 ? null : Promise.reject(r)); },
    // write = [{path, data, serverTime: [field...]}] in one commit
    commit: async function (s, writes) {
      var w = writes.map(function (x) {
        if (x.del) return { delete: DOCS.split("/v1/")[1] + "/" + x.path };
        var f = {}; Object.keys(x.data || {}).forEach(function (k) { f[k] = enc(x.data[k]); });
        var o = { update: { name: DOCS.split("/v1/")[1] + "/" + x.path, fields: f } };
        if (x.mask) o.updateMask = { fieldPaths: x.mask };
        if (x.serverTime) o.updateTransforms = x.serverTime.map(function (k) { return { fieldPath: k, setToServerValue: "REQUEST_TIME" }; });
        if (x.create) o.currentDocument = { exists: false };
        return o;
      });
      var r = await req(s, "POST", DOCS + ":commit", { writes: w });
      if (!r.ok) throw r;
      return r.data;
    },
    // query(parentPath or "", collection, {where:[field, op, value], order:[field, dir], limit})
    query: async function (s, parent, coll, q) {
      var sq = { from: [{ collectionId: coll }] };
      if (q.where) sq.where = { fieldFilter: { field: { fieldPath: q.where[0] }, op: q.where[1], value: enc(q.where[2]) } };
      if (q.order) sq.orderBy = [{ field: { fieldPath: q.order[0] }, direction: q.order[1] || "DESCENDING" }];
      if (q.limit) sq.limit = q.limit;
      var r = await req(s, "POST", DOCS + (parent ? "/" + parent : "") + ":runQuery", { structuredQuery: sq });
      if (!r.ok) throw r;
      return (r.data || []).filter(function (x) { return x.document; }).map(function (x) { return doc(x.document); });
    },
    id: function () { var a = new Uint8Array(10); crypto.getRandomValues(a); return Array.from(a, function (b) { return ("0" + b.toString(16)).slice(-2); }).join(""); }
  };
})();
