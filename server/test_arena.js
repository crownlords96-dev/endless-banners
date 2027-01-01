// Plays two fake phones against a local Arena server: ranked match, a friend
// challenge, the competition table and a player leaving mid-duel.
"use strict";
const { spawn } = require("child_process");
const fs = require("fs");
const os = require("os");
const path = require("path");
const WebSocket = require("ws");
const assert = require("assert");

const PORT = 18096;
const dir = fs.mkdtempSync(path.join(os.tmpdir(), "arena-"));
const srv = spawn(process.execPath, [path.join(__dirname, "arena_server.js")], {
  env: { ...process.env, PORT: String(PORT), DATA_DIR: dir }, stdio: ["ignore", "pipe", "inherit"],
});

function phone(uid, name, power) {
  const ws = new WebSocket(`ws://127.0.0.1:${PORT}`);
  const inbox = [];
  const waiters = [];
  ws.on("message", (raw) => {
    const d = JSON.parse(raw);
    const w = waiters.findIndex((x) => x.t === d.t);
    if (w >= 0) waiters.splice(w, 1)[0].res(d);
    else inbox.push(d);
  });
  const api = {
    send: (o) => ws.send(JSON.stringify(o)),
    next: (t, ms = 5000) => new Promise((res, rej) => {
      const i = inbox.findIndex((x) => x.t === t);
      if (i >= 0) return res(inbox.splice(i, 1)[0]);
      const to = setTimeout(() => rej(new Error(`${uid}: no ${t}`)), ms);
      waiters.push({ t, res: (d) => { clearTimeout(to); res(d); } });
    }),
    close: () => ws.close(),
    open: new Promise((r) => ws.on("open", r)),
  };
  api.hello = async () => {
    await api.open;
    api.send({ t: "hello", v: 1, uid, name, cls: "knight", lvl: 10, power, hero: { hp: 500, atk: 40, def: 10 } });
    return api.next("welcome");
  };
  return api;
}

async function main() {
  await new Promise((r) => srv.stdout.once("data", r));
  const a = phone("player-aaaa", "Ali", 1000), b = phone("player-bbbb", "Badr", 1100);
  const wa = await a.hello(), wb = await b.hello();
  assert.equal(wa.rank.points, 1000);
  assert.equal(wa.rank.tier, "Bronze I"); // 1000 of 0-1100 = top third of Bronze

  // ranked match
  a.send({ t: "queue" }); b.send({ t: "queue" });
  const ma = await a.next("match"), mb = await b.next("match");
  assert.equal(ma.id, mb.id);
  assert.notEqual(ma.host, mb.host);
  assert.equal(ma.opp.name, "Badr");
  assert.equal(ma.opp.hero.atk, 40);
  a.send({ t: "ready" }); b.send({ t: "ready" });
  await a.next("go"); await b.next("go");
  a.send({ t: "st", x: 0.3, hp: 400 });
  assert.equal((await b.next("st")).hp, 400);
  // round 1: Badr falls; a second report for the same round is ignored
  b.send({ t: "ko", loser: "me", r: 1 }); a.send({ t: "ko", loser: "me", r: 1 });
  assert.equal((await a.next("round")).loser, "you");
  assert.equal((await b.next("round")).loser, "me");
  // round 2: the host's clock gives it to Ali
  const host = ma.host ? a : b;
  host.send({ t: "ko", loser: ma.host ? "you" : "me", r: 2 });
  await a.next("round"); await b.next("round");
  const ea = await a.next("end"), eb = await b.next("end");
  assert.equal(ea.win, true); assert.equal(eb.win, false);
  assert.ok(ea.rank.delta > 0 && eb.rank.delta < 0, "rank moves");
  assert.equal(ea.rank.season_delta, 10); assert.equal(eb.rank.season_delta, 2);
  console.log("ranked ok:", ea.rank.tier, ea.rank.points, "/", eb.rank.tier, eb.rank.points);

  // competition table
  a.send({ t: "lb" });
  const lb = await a.next("lb");
  assert.equal(lb.rows[0].name, "Ali"); assert.equal(lb.me.place, 1); assert.equal(lb.rows.length, 2);
  const top = await (await fetch(`http://127.0.0.1:${PORT}/arena/top`)).json();
  assert.equal(top.rows[0].name, "Ali"); assert.equal(top.rows.length, 2); assert.ok(top.ends_at > Date.now());
  assert.ok(!JSON.stringify(top).includes("uid"), "no account ids on the website");
  b.send({ t: "claim" });
  assert.equal((await b.next("claim")).ok, false, "nothing to claim in the first competition");

  // rematch: both ask, a new ranked match starts
  a.send({ t: "rematch" });
  assert.equal((await b.next("rematch_ask")).name, "Ali");
  b.send({ t: "rematch" });
  const ra = await a.next("match"); await b.next("match");
  assert.equal(ra.ranked, true);
  a.send({ t: "quit" });
  await a.next("end"); await b.next("end");
  console.log("rematch ok");

  // friend challenge: no rank change
  a.send({ t: "invite_create" });
  const inv = await a.next("invite");
  b.send({ t: "invite_join", code: inv.code });
  const fa = await a.next("match"); await b.next("match");
  assert.equal(fa.ranked, false);
  a.send({ t: "ready" }); b.send({ t: "ready" });
  await a.next("go"); await b.next("go");
  // Badr leaves mid-duel: Ali wins, nobody's rank moves
  b.close();
  const fe = await a.next("end");
  assert.equal(fe.win, true); assert.equal(fe.reason, "left"); assert.equal(fe.rank.delta, 0);
  console.log("friend + leave ok");
  b.send = () => {};
  a.close();
}

main().then(() => { console.log("ALL ARENA SERVER TESTS PASSED"); srv.kill(); process.exit(0); })
  .catch((e) => { console.error(e); srv.kill(); process.exit(1); });
