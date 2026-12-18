// Firebase sign-in token check for the Arena server (VERIFY_TOKENS=1).
// A Firebase ID token is an RS256 JWT signed by Google; it is checked with
// Node's crypto against Google's public certificates, no extra package.
"use strict";
const crypto = require("crypto");

const FB_PROJECT = process.env.FIREBASE_PROJECT_ID || "crown96-88dc3";
const FB_CERTS = "https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com";
let certCache = { at: 0, ttl: 0, keys: {} };

function fetchCerts() {
  return new Promise((resolve, reject) => {
    require("https").get(FB_CERTS, (res) => {
      let body = "";
      res.on("data", (d) => (body += d));
      res.on("end", () => {
        try {
          const m = /max-age=(\d+)/.exec(res.headers["cache-control"] || "");
          certCache = { at: Date.now(), ttl: (m ? +m[1] : 3600) * 1000, keys: JSON.parse(body) };
          resolve(certCache.keys);
        } catch (e) { reject(e); }
      });
    }).on("error", reject);
  });
}
async function googleCerts() {
  if (Date.now() - certCache.at < certCache.ttl && Object.keys(certCache.keys).length) return certCache.keys;
  return fetchCerts();
}
function b64json(part) {
  return JSON.parse(Buffer.from(part, "base64url").toString("utf8"));
}
// Throws when the token is not a valid, current Firebase token of FB_PROJECT; returns the uid.
async function checkFirebaseToken(tok, certs = null, now = Date.now() / 1000) {
  const parts = String(tok).split(".");
  if (parts.length !== 3) throw new Error("shape");
  const head = b64json(parts[0]);
  const pay = b64json(parts[1]);
  if (head.alg !== "RS256" || !head.kid) throw new Error("alg");
  const keys = certs || (await googleCerts());
  const pem = keys[head.kid];
  if (!pem) throw new Error("kid");
  const ok = crypto.createVerify("RSA-SHA256").update(parts[0] + "." + parts[1]).verify(pem, Buffer.from(parts[2], "base64url"));
  if (!ok) throw new Error("signature");
  if (pay.aud !== FB_PROJECT || pay.iss !== "https://securetoken.google.com/" + FB_PROJECT) throw new Error("project");
  if (!(pay.exp > now - 30) || !(pay.iat < now + 300)) throw new Error("time");
  if (typeof pay.sub !== "string" || !pay.sub || pay.sub.length > 128) throw new Error("sub");
  return pay.sub;
}
module.exports = { checkFirebaseToken, FB_PROJECT };
