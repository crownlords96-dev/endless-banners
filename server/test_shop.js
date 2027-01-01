// Checks shop.js (web shop payments) with Xsolla, Google and Firestore replaced by stand-ins.
"use strict";
const assert = require("assert");
const crypto = require("crypto");
const http = require("http");
const fs = require("fs");
const path = require("path");

const { privateKey } = crypto.generateKeyPairSync("rsa", { modulusLength: 2048 });
process.env.XSOLLA_PROJECT_ID = "123456";
process.env.XSOLLA_API_KEY = "test-api-key";
process.env.XSOLLA_WEBHOOK_SECRET = "test-secret";
process.env.XSOLLA_SANDBOX = "1";
process.env.FIREBASE_SA = JSON.stringify({ client_email: "shop@test.iam.gserviceaccount.com",
  private_key: privateKey.export({ type: "pkcs8", format: "pem" }) });
const shop = require("./shop");

// The catalogue must match the website's shop.json.
const web = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "website", "shop.json"), "utf8"));
assert.strictEqual(web.web_extra, shop.WEB_EXTRA, "web_extra");
for (const it of web.items) {
  assert.ok(shop.PACKS[it.pid], "pack " + it.pid);
  assert.strictEqual(shop.PACKS[it.pid].gems, it.gems, "gems " + it.pid);
  assert.strictEqual(shop.PACKS[it.pid].usd, it.usd, "usd " + it.pid);
}
assert.strictEqual(shop.gemsFor("gems_3"), 1320);
assert.strictEqual(web.gift.gems, shop.GIFT_GEMS, "daily gift");
// Daily chests and supplies: the same ids, prices and gems in the server, the website and the game.
const gd = fs.readFileSync(path.join(__dirname, "..", "scripts", "offers.gd"), "utf8");
assert.deepStrictEqual(web.offers.map((o) => o.pid).sort(), Object.keys(shop.OFFERS).sort());
for (const o of web.offers) {
  assert.strictEqual(shop.OFFERS[o.pid].usd, o.usd, "usd " + o.pid);
  assert.strictEqual(shop.OFFERS[o.pid].gems, o.gems, "gems " + o.pid);
  const line = gd.split("\n").find((l) => l.includes(`"pid": "${o.pid}"`));
  assert.ok(line && line.includes(`"price": "$${o.usd}"`), "game price " + o.pid);
  if (o.pid !== "daily_all") assert.ok(line.includes(`"gems": ${o.gems},`), "game gems " + o.pid);
}
console.log("ok  catalogue matches the website and the game");

const calls = [];
const store = {};   // firestore documents by path
shop._setSend(async (method, url, headers, body) => {
  calls.push({ method, url, headers, body });
  if (url.startsWith("https://oauth2.googleapis.com/token")) return { status: 200, json: { access_token: "g-tok", expires_in: 3600 }, text: "" };
  if (url.includes("/admin/payment/token")) return { status: 201, json: { token: "pay-tok", order_id: 99 }, text: "" };
  if (url.includes("firestore.googleapis.com")) {
    const u = new URL(url);
    if (method === "GET") {
      const d = store[u.pathname.split("/documents/")[1]];
      return { status: d ? 200 : 404, json: d ? { fields: d } : null, text: "" };
    }
    const p = u.pathname.split("/documents/")[1] + "/" + u.searchParams.get("documentId");
    if (store[p]) return { status: 409, json: null, text: "ALREADY_EXISTS" };
    store[p] = JSON.parse(body).fields;
    return { status: 200, json: {}, text: "" };
  }
  return { status: 404, json: null, text: "" };
});
const fakeJwt = (pay) => "h." + Buffer.from(JSON.stringify(pay)).toString("base64url") + ".s";
shop._setVerify(async (tok) => {
  const pay = JSON.parse(Buffer.from(tok.split(".")[1], "base64url").toString("utf8"));
  if (!pay.sub) throw new Error("bad");
  return pay.sub;
});

const server = http.createServer((req, res) => { if (!shop.handle(req, res)) { res.writeHead(404); res.end(); } });
function post(p, body, headers = {}) {
  return new Promise((resolve, reject) => {
    const data = typeof body === "string" ? body : JSON.stringify(body);
    const req = http.request({ host: "127.0.0.1", port: server.address().port, path: p, method: "POST",
      headers: Object.assign({ "content-type": "application/json", "content-length": Buffer.byteLength(data) }, headers) }, (res) => {
      let t = ""; res.on("data", (d) => (t += d)); res.on("end", () => resolve({ status: res.statusCode, body: t, headers: res.headers }));
    });
    req.on("error", reject); req.end(data);
  });
}
const sign = (raw) => "Signature " + crypto.createHash("sha1").update(raw + "test-secret").digest("hex");
const hook = (obj, sig) => { const raw = JSON.stringify(obj); return post("/xsolla/webhook", raw, { authorization: sig || sign(raw) }); };

server.listen(0, async () => {
  try {
    // --- start a purchase ---
    const player = fakeJwt({ sub: "PlayerUid123", email: "p@example.com", firebase: { sign_in_provider: "password" } });
    let r = await post("/shop/token", { sku: "gems_4", token: player, lang: "ar" }, { "x-forwarded-for": "5.36.1.2" });
    assert.strictEqual(r.status, 200, r.body);
    assert.strictEqual(JSON.parse(r.body).url, "https://sandbox-secure.xsolla.com/paystation4/?token=pay-tok");
    assert.strictEqual(r.headers["access-control-allow-origin"], "https://crownbot.app");
    const tc = calls.find((c) => c.url.includes("/admin/payment/token"));
    assert.strictEqual(tc.url, "https://store.xsolla.com/api/v3/project/123456/admin/payment/token");
    assert.strictEqual(tc.headers.authorization, "Basic " + Buffer.from("123456:test-api-key").toString("base64"));
    assert.strictEqual(tc.headers["X-User-Ip"], "5.36.1.2");
    const tb = JSON.parse(tc.body);
    assert.deepStrictEqual(tb.purchase.items, [{ sku: "gems_4", quantity: 1 }]);
    assert.strictEqual(tb.user.id.value, "PlayerUid123");
    assert.strictEqual(tb.user.email.value, "p@example.com");
    assert.strictEqual(tb.sandbox, true);
    assert.strictEqual(tb.settings.language, "ar");
    console.log("ok  token for a signed-in player");

    r = await post("/shop/token", { sku: "gems_99", token: player });
    assert.strictEqual(r.status, 400); console.log("ok  unknown pack refused");
    r = await post("/shop/token", { sku: "gems_1", token: fakeJwt({ email: "x" }) });
    assert.strictEqual(r.status, 401); console.log("ok  bad sign-in refused");
    r = await post("/shop/token", { sku: "gems_1", token: fakeJwt({ sub: "GuestUid999", firebase: { sign_in_provider: "anonymous" } }) });
    assert.strictEqual(r.status, 403); console.log("ok  guest (no account) refused");

    // --- webhooks ---
    r = await hook({ notification_type: "user_validation", user: { id: "PlayerUid123" } }, "Signature " + "0".repeat(40));
    assert.strictEqual(r.status, 400); assert.strictEqual(JSON.parse(r.body).error.code, "INVALID_SIGNATURE");
    console.log("ok  wrong signature refused");
    r = await hook({ notification_type: "user_validation", user: { id: "PlayerUid123" } });
    assert.strictEqual(r.status, 204); console.log("ok  user_validation accepts a player");
    r = await hook({ notification_type: "user_validation", user: { id: "../x" } });
    assert.strictEqual(r.status, 400); assert.strictEqual(JSON.parse(r.body).error.code, "INVALID_USER");
    console.log("ok  user_validation refuses a bad id");

    const paid = { notification_type: "order_paid", items: [{ sku: "gems_4", quantity: 1 }, { sku: "gems_1", quantity: 2 }],
      order: { id: 5551234, status: "paid" }, user: { external_id: "PlayerUid123", email: "p@example.com" } };
    r = await hook(paid);
    assert.strictEqual(r.status, 204, r.body);
    const doc = store["inbox/PlayerUid123/items/x5551234"];
    assert.ok(doc, "letter written");
    assert.strictEqual(doc.gems.integerValue, String(2750 + 110 * 2));
    assert.strictEqual(doc.got.booleanValue, false);
    assert.strictEqual(doc.test.booleanValue, true);
    const fc = calls.find((c) => c.url.includes("firestore"));
    assert.strictEqual(fc.headers.authorization, "Bearer g-tok");
    console.log("ok  order_paid writes one letter with", doc.gems.integerValue, "gems");
    r = await hook(paid);
    assert.strictEqual(r.status, 204);
    assert.strictEqual(Object.keys(store).length, 1);
    console.log("ok  the same order twice gives the gems once");

    // --- daily chests and supplies ---
    const tokenFor = (sku) => post("/shop/token", { sku, token: player });
    const pay = (id, sku) => hook({ notification_type: "order_paid", items: [{ sku, quantity: 1 }], order: { id }, user: { external_id: "PlayerUid123" } });
    assert.strictEqual((await tokenFor("daily_1")).status, 200);
    assert.strictEqual((await tokenFor("daily_all")).status, 200);
    assert.strictEqual((await pay(71, "daily_1")).status, 204);
    const dl = store["inbox/PlayerUid123/items/x71"];
    assert.strictEqual(dl.offer.stringValue, "daily_1");
    assert.strictEqual(dl.gems.integerValue, "0");
    r = await tokenFor("daily_1");
    assert.strictEqual(r.status, 409); assert.strictEqual(JSON.parse(r.body).error, "today");
    assert.strictEqual((await tokenFor("daily_all")).status, 409);
    assert.strictEqual((await tokenFor("daily_2")).status, 200);
    console.log("ok  a daily chest is sold once a day, and closes the bundle");
    await pay(72, "daily_all");
    assert.strictEqual((await tokenFor("daily_3")).status, 409);
    console.log("ok  the bundle closes every chest");
    await pay(73, "sup_gems");
    assert.strictEqual(store["inbox/PlayerUid123/items/x73"].offer.stringValue, "sup_gems");
    assert.ok(/Supplies page/.test(store["inbox/PlayerUid123/items/x73"].body.stringValue));
    assert.strictEqual((await tokenFor("sup_gems")).status, 200);
    console.log("ok  a supply letter names the supply");

    // --- the free daily gift of the website ---
    const gift = (token) => post("/shop/gift", { token });
    r = await gift(player);
    assert.strictEqual(r.status, 200); assert.strictEqual(JSON.parse(r.body).gems, shop.GIFT_GEMS);
    const day = Math.floor(Date.now() / 86400000);
    const gl = store[`inbox/PlayerUid123/items/gift${day}`];
    assert.strictEqual(gl.gems.integerValue, String(shop.GIFT_GEMS)); assert.strictEqual(gl.got.booleanValue, false);
    assert.strictEqual(gl.packs.stringValue, "", "a gift never uses up a first purchase");
    assert.strictEqual((await gift(player)).status, 409);
    assert.strictEqual((await gift(fakeJwt({ email: "x" }))).status, 401);
    assert.strictEqual((await gift(fakeJwt({ sub: "GuestUid999", firebase: { sign_in_provider: "anonymous" } }))).status, 403);
    assert.strictEqual((await post("/shop/gift", "null")).status, 401);
    const sa = process.env.FIREBASE_SA; delete process.env.FIREBASE_SA;
    assert.strictEqual((await gift(player)).status, 503); process.env.FIREBASE_SA = sa;
    console.log("ok  the daily gift: once a day, accounts only, shut without the server key");

    const g = calls.find((c) => c.url.startsWith("https://oauth2"));
    const jwt = new URLSearchParams(g.body).get("assertion").split(".");
    assert.strictEqual(JSON.parse(Buffer.from(jwt[1], "base64url")).scope, "https://www.googleapis.com/auth/datastore");
    console.log("ok  service-account sign-in for Firestore");

    console.log("ALL SHOP TESTS PASSED");
    server.close();
  } catch (e) { console.error(e); process.exit(1); }
});
