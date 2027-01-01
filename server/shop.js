// Web shop payments (crownbot.app/shop.html) through Xsolla, served by the Arena server.
//
//   POST /shop/token     {sku, token, lang}  -> {url}   a signed-in player starts a purchase:
//        the Firebase sign-in token is checked, Xsolla makes a payment token for that player and
//        pack, and the page opens Xsolla's payment window at the returned url.
//   POST /xsolla/webhook                                 Xsolla tells us about the purchase:
//        user_validation (is this a real player?) and order_paid (deliver the gems). A paid order
//        becomes a letter in the player's own inbox, Firestore inbox/<uid>/items/x<order id>,
//        which the game's Mail page shows with a Claim button. The order id is the document id,
//        so a webhook Xsolla sends twice still gives the gems once.
//
//   GET  /shop/gift      -> {open, gems}                is the free daily gift being given out?
//   POST /shop/gift      {token}  -> {gems}             the free daily gift of the website: a letter
//        with a few gems, once a day (UTC) for each account (the day is part of the letter's id).
//
// Env (set on the server host, never in the repository):
//   XSOLLA_PROJECT_ID      the project id from Xsolla Publisher Account
//   XSOLLA_API_KEY         an API key (Company settings > API keys), used as Basic auth project:key
//   XSOLLA_WEBHOOK_SECRET  the project's webhook secret key (Project > Webhooks)
//   XSOLLA_SANDBOX         "1" = test payments (sandbox-secure.xsolla.com); remove for real money
//   FIREBASE_SA            the Firebase service account key (the whole JSON file as one value),
//                          lets the server write the inbox letters
//   SHOP_ORIGIN            the website allowed to call /shop/token (default https://crownbot.app)
"use strict";
const crypto = require("crypto");
const https = require("https");
const { checkFirebaseToken, FB_PROJECT } = require("./firebase_token");

// Same packs as website/shop.json and the game's scripts/store.gd GEM_PACKS (test_shop.js checks).
const WEB_EXTRA = 10;   // % more gems than the same pack in the game
const PACKS = {
  gems_1: { gems: 100, usd: 0.99 }, gems_2: { gems: 550, usd: 4.99 }, gems_3: { gems: 1200, usd: 9.99 },
  gems_4: { gems: 2500, usd: 19.99 }, gems_5: { gems: 6500, usd: 49.99 }, gems_6: { gems: 14000, usd: 99.99 },
};
// Daily chests and supplies: the game's scripts/offers.gd (same ids, prices and gems), no web extra.
// Their letter carries only the id; the game knows the contents and books the days.
const OFFERS = {
  daily_1: { gems: 120, usd: 0.99 }, daily_2: { gems: 240, usd: 1.99 }, daily_3: { gems: 360, usd: 2.99 },
  daily_all: { gems: 720, usd: 3.99 },
  sup_gems: { gems: 1200, usd: 9.99 }, sup_shards: { gems: 1800, usd: 14.99 },
  sup_books: { gems: 550, usd: 4.99 }, sup_mats: { gems: 550, usd: 4.99 },
};
const GIFT_GEMS = 10;   // the free daily gift (website/shop.json "gift", test_shop.js checks)
const gemsFor = (sku) => (PACKS[sku] ? Math.round(PACKS[sku].gems * (1 + WEB_EXTRA / 100)) : 0);

const env = (k, d = "") => process.env[k] || d;
const sandbox = () => env("XSOLLA_SANDBOX") === "1";
const origin = () => env("SHOP_ORIGIN", "https://crownbot.app");
const configured = () => !!(env("XSOLLA_PROJECT_ID") && env("XSOLLA_API_KEY") && env("XSOLLA_WEBHOOK_SECRET") && env("FIREBASE_SA"));
const UID_RE = /^[A-Za-z0-9]{6,128}$/;

// ---------------- small https helper ----------------
function request(method, url, headers, body) {
  return new Promise((resolve, reject) => {
    const u = new URL(url);
    const req = https.request({ method, hostname: u.hostname, path: u.pathname + u.search, headers }, (res) => {
      let data = "";
      res.on("data", (d) => (data += d));
      res.on("end", () => {
        let json = null;
        try { json = data ? JSON.parse(data) : null; } catch (e) { json = null; }
        resolve({ status: res.statusCode, json, text: data });
      });
    });
    req.on("error", reject);
    req.setTimeout(15000, () => req.destroy(new Error("timeout")));
    if (body) req.write(body);
    req.end();
  });
}
let send = request;   // tests replace this
let verify = (tok) => checkFirebaseToken(tok);

// ---------------- Firestore as the service account ----------------
let gtoken = { tok: "", exp: 0 };
async function googleToken() {
  if (gtoken.tok && Date.now() < gtoken.exp - 60000) return gtoken.tok;
  const sa = JSON.parse(env("FIREBASE_SA"));
  const now = Math.floor(Date.now() / 1000);
  const b64 = (o) => Buffer.from(JSON.stringify(o)).toString("base64url");
  const head = b64({ alg: "RS256", typ: "JWT" });
  const claim = b64({ iss: sa.client_email, scope: "https://www.googleapis.com/auth/datastore",
    aud: "https://oauth2.googleapis.com/token", iat: now, exp: now + 3600 });
  const sig = crypto.createSign("RSA-SHA256").update(head + "." + claim).sign(sa.private_key).toString("base64url");
  const body = "grant_type=" + encodeURIComponent("urn:ietf:params:oauth:grant-type:jwt-bearer") + "&assertion=" + head + "." + claim + "." + sig;
  const r = await send("POST", "https://oauth2.googleapis.com/token", { "content-type": "application/x-www-form-urlencoded", "content-length": Buffer.byteLength(body) }, body);
  if (r.status !== 200 || !r.json || !r.json.access_token) throw new Error("google token " + r.status);
  gtoken = { tok: r.json.access_token, exp: Date.now() + Number(r.json.expires_in || 3600) * 1000 };
  return gtoken.tok;
}
function fsValue(v) {
  if (typeof v === "string") return { stringValue: v };
  if (typeof v === "boolean") return { booleanValue: v };
  if (Number.isInteger(v)) return { integerValue: String(v) };
  if (typeof v === "number") return { doubleValue: v };
  return { nullValue: null };
}
// Creates inbox/<uid>/items/<id> once. Returns "made", "had" (already there) or throws.
async function writeLetter(uid, id, data) {
  const tok = await googleToken();
  const fields = {};
  for (const k of Object.keys(data)) fields[k] = fsValue(data[k]);
  const body = JSON.stringify({ fields });
  const url = `https://firestore.googleapis.com/v1/projects/${FB_PROJECT}/databases/(default)/documents/inbox/${uid}/items?documentId=${id}`;
  const r = await send("POST", url, { authorization: "Bearer " + tok, "content-type": "application/json", "content-length": Buffer.byteLength(body) }, body);
  if (r.status === 200) return "made";
  if (r.status === 409) return "had";
  throw new Error("firestore " + r.status + " " + r.text.slice(0, 200));
}

// Which daily chests a player bought on the web today (UTC): one marker document each in
// shop_days/ (no rule opens that collection, so only this server sees it).
const utcDay = () => Math.floor(Date.now() / 86400000);
const dayDoc = (uid, sku) => `${uid}_${utcDay()}_${sku}`;
const docsUrl = () => `https://firestore.googleapis.com/v1/projects/${FB_PROJECT}/databases/(default)/documents/shop_days`;
async function boughtToday(uid, sku) {
  if (!/^daily_/.test(sku)) return false;
  // the bundle holds all three chests, so it closes them and one of them closes it
  const look = sku === "daily_all" ? ["daily_1", "daily_2", "daily_3", "daily_all"] : [sku, "daily_all"];
  const tok = await googleToken();
  const rs = await Promise.all(look.map((s) => send("GET", docsUrl() + "/" + dayDoc(uid, s), { authorization: "Bearer " + tok })));
  for (const r of rs) if (r.status !== 200 && r.status !== 404) throw new Error("firestore " + r.status);
  return rs.some((r) => r.status === 200);
}
async function markToday(uid, sku) {
  const tok = await googleToken();
  const body = JSON.stringify({ fields: { t: fsValue(Math.floor(Date.now() / 1000)) } });
  await send("POST", docsUrl() + "?documentId=" + dayDoc(uid, sku), { authorization: "Bearer " + tok, "content-type": "application/json", "content-length": Buffer.byteLength(body) }, body);
}

// ---------------- Xsolla ----------------
function checkSignature(raw, header) {
  const m = /^Signature ([0-9a-f]{40})$/i.exec(String(header || "").trim());
  if (!m) return false;
  const want = crypto.createHash("sha1").update(raw + env("XSOLLA_WEBHOOK_SECRET"), "utf8").digest("hex");
  return crypto.timingSafeEqual(Buffer.from(want), Buffer.from(m[1].toLowerCase()));
}
async function makeToken(uid, email, sku, lang, ip) {
  const user = { id: { value: uid } };
  if (email) user.email = { value: email };
  const headers = { "content-type": "application/json",
    authorization: "Basic " + Buffer.from(env("XSOLLA_PROJECT_ID") + ":" + env("XSOLLA_API_KEY")).toString("base64") };
  if (/^\d{1,3}(\.\d{1,3}){3}$/.test(ip || "")) headers["X-User-Ip"] = ip;
  else user.country = { value: "US", allow_modify: true };
  const body = JSON.stringify({
    sandbox: sandbox(), user,
    purchase: { items: [{ sku, quantity: 1 }] },
    settings: { language: lang === "ar" ? "ar" : "en", currency: "USD", return_url: origin() + "/shop.html?paid=1" },
  });
  headers["content-length"] = Buffer.byteLength(body);
  const r = await send("POST", `https://store.xsolla.com/api/v3/project/${env("XSOLLA_PROJECT_ID")}/admin/payment/token`, headers, body);
  if (r.status !== 200 && r.status !== 201) throw new Error("xsolla token " + r.status + " " + r.text.slice(0, 200));
  const host = sandbox() ? "https://sandbox-secure.xsolla.com" : "https://secure.xsolla.com";
  return host + "/paystation4/?token=" + encodeURIComponent(r.json.token);
}
// What one paid order holds: the gems of all its gem packs together, and its offers by id.
function letterFor(order) {
  let gems = 0;
  const names = [];
  const offers = [];
  for (const it of order.items || []) {
    const n = Math.max(1, parseInt(it.quantity || 1, 10));
    const g = gemsFor(String(it.sku || ""));
    if (g > 0) { gems += g * n; names.push(String(it.sku)); }
    if (OFFERS[it.sku]) for (let i = 0; i < n; i++) offers.push(String(it.sku));
  }
  return { gems, names, offers };
}

// ---------------- HTTP ----------------
function readBody(req, max = 64 * 1024) {
  return new Promise((resolve, reject) => {
    let data = "";
    req.setEncoding("utf8");
    req.on("data", (d) => { data += d; if (data.length > max) { reject(new Error("big")); req.destroy(); } });
    req.on("end", () => resolve(data));
    req.on("error", reject);
  });
}
function reply(res, code, obj, extra = {}) {
  res.writeHead(code, Object.assign({ "content-type": "application/json" }, extra));
  res.end(obj === null ? "" : JSON.stringify(obj));
}
const xerr = (res, code, msg) => reply(res, 400, { error: { code, message: msg } });
const cors = () => ({ "access-control-allow-origin": origin(), "access-control-allow-methods": "GET, POST, OPTIONS",
  "access-control-allow-headers": "content-type", "vary": "origin" });

async function onToken(req, res) {
  const h = cors();
  if (req.method === "OPTIONS") { res.writeHead(204, h); res.end(); return; }
  if (!configured()) return reply(res, 503, { error: "soon" }, h);
  let q;
  try { q = JSON.parse(await readBody(req, 8192)); } catch (e) { return reply(res, 400, { error: "body" }, h); }
  if (!PACKS[q.sku] && !OFFERS[q.sku]) return reply(res, 400, { error: "sku" }, h);
  let uid, email = "";
  try {
    uid = await verify(q.token);
    const pay = JSON.parse(Buffer.from(String(q.token).split(".")[1], "base64url").toString("utf8"));
    email = pay.email || "";
    if (pay.firebase && pay.firebase.sign_in_provider === "anonymous") return reply(res, 403, { error: "account" }, h);
  } catch (e) { return reply(res, 401, { error: "signin" }, h); }
  const ip = String(req.headers["x-forwarded-for"] || req.socket.remoteAddress || "").split(",")[0].trim().replace(/^::ffff:/, "");
  try {
    if (await boughtToday(uid, q.sku)) return reply(res, 409, { error: "today" }, h);
    const url = await makeToken(uid, email, q.sku, q.lang, ip);
    reply(res, 200, { url }, h);
  } catch (e) {
    console.log("shop token failed", e.message);
    reply(res, 502, { error: "provider" }, h);
  }
}

// The signed-in player behind a request's token, or null when the answer was already sent.
// Guests have no account the game could find again, so they get nothing here.
async function playerOf(q, res, h) {
  try {
    const uid = await verify(q.token);
    const pay = JSON.parse(Buffer.from(String(q.token).split(".")[1], "base64url").toString("utf8"));
    if (!UID_RE.test(uid)) throw new Error("uid");
    if (pay.firebase && pay.firebase.sign_in_provider === "anonymous") { reply(res, 403, { error: "account" }, h); return null; }
    return uid;
  } catch (e) { reply(res, 401, { error: "signin" }, h); return null; }
}
async function onGift(req, res) {
  const h = cors();
  if (req.method === "OPTIONS") { res.writeHead(204, h); res.end(); return; }
  const open = !!env("FIREBASE_SA");
  if (req.method === "GET") return reply(res, 200, { open, gems: GIFT_GEMS }, h);
  if (!open) return reply(res, 503, { error: "soon" }, h);
  let q;
  try { q = JSON.parse(await readBody(req, 8192)) || {}; } catch (e) { return reply(res, 400, { error: "body" }, h); }
  const uid = await playerOf(q, res, h);
  if (!uid) return;
  try {
    const got = await writeLetter(uid, "gift" + utcDay(), {
      title: "Your daily web gift", body: `${GIFT_GEMS} free gems from crownbot.app. Press Claim to add them, and come back tomorrow for more.`,
      gems: GIFT_GEMS, offer: "", packs: "", got: false, t: Math.floor(Date.now() / 1000),
    });
    if (got === "had") return reply(res, 409, { error: "today" }, h);
    reply(res, 200, { gems: GIFT_GEMS }, h);
  } catch (e) {
    console.log("gift failed", e.message);
    reply(res, 502, { error: "provider" }, h);
  }
}

async function onWebhook(req, res) {
  if (req.method !== "POST") return reply(res, 405, null);
  let raw;
  try { raw = await readBody(req); } catch (e) { return xerr(res, "INVALID_PARAMETER", "Too big"); }
  if (!env("XSOLLA_WEBHOOK_SECRET") || !checkSignature(raw, req.headers.authorization)) return xerr(res, "INVALID_SIGNATURE", "Invalid signature");
  let w;
  try { w = JSON.parse(raw); } catch (e) { return xerr(res, "INVALID_PARAMETER", "Bad JSON"); }
  const kind = String(w.notification_type || "");
  const uid = String((w.user && (w.user.external_id || w.user.id)) || "");
  if (kind === "user_validation") {
    return UID_RE.test(uid) ? reply(res, 204, null) : xerr(res, "INVALID_USER", "Invalid user");
  }
  if (kind !== "order_paid") return reply(res, 204, null);   // payment, refund, order_canceled: nothing to do yet
  const order = w.order || {};
  const oid = String(order.id || "").replace(/[^0-9A-Za-z_-]/g, "");
  if (!UID_RE.test(uid) || !oid) return xerr(res, "INVALID_PARAMETER", "No user or order");
  const { gems, names, offers } = letterFor(w);
  if (gems <= 0 && !offers.length) { console.log("order", oid, "has no known product", JSON.stringify(w.items || [])); return reply(res, 204, null); }
  const test = !!(w.billing && w.billing.transaction && Number(w.billing.transaction.dry_run) === 1) || sandbox();
  try {
    const got = await writeLetter(uid, "x" + oid, {
      title: test ? "Test purchase" : "Thank you for your purchase",
      body: offers.length ? "Your order from the Crown 96 web shop is here. Press Claim to take it."
        + (offers.some((s) => s.startsWith("sup_")) ? " Your supply has started: claim its gift every day in the Store, on the Supplies page. A missed day is lost." : "")
        : `Your ${gems.toLocaleString("en-US")} gems from the Crown 96 web shop are here. Press Claim to add them.`,
      gems, offer: offers.join(","), order: oid, packs: names.concat(offers).join(","), test, got: false, t: Math.floor(Date.now() / 1000),
    });
    console.log("order", oid, "uid", uid, "gems", gems, offers.join(","), got);
    if (got === "made") {
      for (const s of offers) if (s.startsWith("daily_")) await markToday(uid, s).catch((e) => console.log("day mark failed", e.message));
    }
    reply(res, 204, null);
  } catch (e) {
    console.log("order", oid, "letter failed", e.message);
    reply(res, 500, { error: "retry" });   // Xsolla sends it again later
  }
}

// Returns true when the request was a shop request (and is being answered).
function handle(req, res) {
  const p = String(req.url || "").split("?")[0];
  if (p === "/shop/token") { onToken(req, res); return true; }
  if (p === "/shop/gift") { onGift(req, res); return true; }
  if (p === "/xsolla/webhook") { onWebhook(req, res); return true; }
  return false;
}

module.exports = { handle, gemsFor, PACKS, OFFERS, WEB_EXTRA, GIFT_GEMS, checkSignature, letterFor, configured,
  _setSend: (f) => { send = f; gtoken = { tok: "", exp: 0 }; }, _setVerify: (f) => { verify = f; } };
