// Checks firebase_token.js with a test key pair standing in for Google's keys.
"use strict";
const crypto = require("crypto");
const assert = require("assert");
const { checkFirebaseToken, FB_PROJECT } = require("./firebase_token");

const { privateKey, publicKey } = crypto.generateKeyPairSync("rsa", { modulusLength: 2048 });
const certs = { k1: publicKey.export({ type: "spki", format: "pem" }) };
const now = Math.floor(Date.now() / 1000);
function jwt(pay, head = { alg: "RS256", kid: "k1" }, key = privateKey) {
  const p = Buffer.from(JSON.stringify(head)).toString("base64url") + "." + Buffer.from(JSON.stringify(pay)).toString("base64url");
  return p + "." + crypto.createSign("RSA-SHA256").update(p).sign(key).toString("base64url");
}
const good = { aud: FB_PROJECT, iss: "https://securetoken.google.com/" + FB_PROJECT, sub: "player-123", iat: now - 10, exp: now + 3000 };

(async () => {
  assert.strictEqual(await checkFirebaseToken(jwt(good), certs), "player-123");
  const bad = async (tok, why) => {
    await assert.rejects(checkFirebaseToken(tok, certs), undefined, why);
  };
  await bad(jwt({ ...good, exp: now - 600 }), "expired");
  await bad(jwt({ ...good, aud: "other-project" }), "other project");
  await bad(jwt({ ...good, iss: "https://evil" }), "issuer");
  await bad(jwt({ ...good, sub: "" }), "no player");
  await bad(jwt(good, { alg: "none", kid: "k1" }), "alg none");
  await bad(jwt(good, { alg: "RS256", kid: "nope" }), "unknown key");
  const other = crypto.generateKeyPairSync("rsa", { modulusLength: 2048 }).privateKey;
  await bad(jwt(good, undefined, other), "wrong signer");
  const t = jwt(good).split(".");
  t[1] = Buffer.from(JSON.stringify({ ...good, sub: "someone-else" })).toString("base64url");
  await bad(t.join("."), "edited token");
  await bad("not.a.token.at.all", "shape");
  console.log("ALL TOKEN TESTS PASSED");
})().catch((e) => { console.error(e); process.exit(1); });
