// The weekend World Boss against a local Arena server: the schedule, the three
// tries a day, the shared health bar, the kill and the prizes.
"use strict";
const { spawn } = require("child_process");
const fs = require("fs");
const os = require("os");
const path = require("path");
const WebSocket = require("ws");
const assert = require("assert");

const PORT = 18097;
function server(epoch) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "event-"));
  return spawn(process.execPath, [path.join(__dirname, "arena_server.js")], {
    env: { ...process.env, PORT: String(PORT), DATA_DIR: dir, VERIFY_TOKENS: "0", EVENT_EPOCH: epoch, BOSS_HP: "1000", BOSS_MAX_HIT: "600" },
    stdio: ["ignore", "pipe", "inherit"],
  });
}
function phone(uid, name) {
  const ws = new WebSocket(`ws://127.0.0.1:${PORT}`);
  const inbox = [], waiters = [];
  ws.on("message", (raw) => {
    const d = JSON.parse(raw);
    const w = waiters.findIndex((x) => x.t === d.t);
    if (w >= 0) waiters.splice(w, 1)[0](d); else inbox.push(d);
  });
  const api = {
    send: (o) => ws.send(JSON.stringify(o)),
    next: (t) => new Promise((res, rej) => {
      const i = inbox.findIndex((x) => x.t === t);
      if (i >= 0) return res(inbox.splice(i, 1)[0]);
      const to = setTimeout(() => rej(new Error(`${uid}: no ${t}`)), 5000);
      waiters.push(Object.assign((d) => { clearTimeout(to); res(d); }, { t }));
    }),
    ask: (o, t) => { api.send(o); return api.next(t); },
    close: () => ws.close(),
    open: new Promise((r) => ws.on("open", r)),
  };
  api.hello = async () => {
    await api.open;
    return api.ask({ t: "hello", v: 1, uid, name, cls: "knight", lvl: 5, power: 100, hero: {} }, "welcome");
  };
  return api;
}
const iso = (ms) => new Date(ms).toISOString();

async function main() {
  // a boss week that began an hour ago
  let srv = server(iso(Date.now() - 3600 * 1000));
  await new Promise((r) => srv.stdout.once("data", r));
  const a = phone("player-aaaa", "Ali"), b = phone("player-bbbb", "Badr");
  await a.hello(); await b.hello();
  let ev = await a.ask({ t: "event" }, "event");
  assert.equal(ev.kind, "boss"); assert.equal(ev.active, true); assert.equal(ev.next_kind, "civ");
  assert.equal(ev.boss.hp, 1000); assert.equal(ev.me.tries, 3);
  assert.equal(Math.round((ev.ends_at - ev.starts_at) / 3600000), 48);

  // a hit with no fight started is refused
  assert.equal((await a.ask({ t: "boss_hit", dmg: 500 }, "boss_done")).ok, false);
  // Ali: three fights, each capped at 600; the third try is the day's last
  let go = await a.ask({ t: "boss_start", civ: "arabia" }, "boss_go");
  assert.equal(go.ok, true); assert.equal(go.secs, 60); assert.equal(go.tries, 2);
  let done = await a.ask({ t: "boss_hit", dmg: 9999 }, "boss_done");
  assert.equal(done.dmg, 600); assert.equal(done.info.boss.hp, 400); assert.equal(done.killed, false);
  // the same fight cannot be reported twice
  assert.equal((await a.ask({ t: "boss_hit", dmg: 100 }, "boss_done")).ok, false);
  // Badr lands the kill
  await b.ask({ t: "boss_start" }, "boss_go");
  done = await b.ask({ t: "boss_hit", dmg: 450 }, "boss_done");
  assert.equal(done.killed, true); assert.equal(done.info.boss.hp, 0);
  assert.equal(done.info.top[0].name, "Ali"); assert.equal(done.info.top[1].name, "Badr");
  assert.equal(done.info.top[0].civ, "arabia"); assert.equal(done.info.top[1].civ, "");
  // nobody starts a fight with a dead boss
  assert.equal((await a.ask({ t: "boss_start" }, "boss_go")).why, "dead");
  // the prize: once each
  ev = await a.ask({ t: "event" }, "event");
  assert.equal(ev.prize.bracket, "top"); assert.equal(ev.prize.place, 1);
  let cl = await a.ask({ t: "event_claim", id: ev.prize.id }, "event_claim");
  assert.equal(cl.ok, true); assert.equal(cl.bracket, "top");
  assert.equal((await a.ask({ t: "event_claim", id: ev.prize.id }, "event_claim")).ok, false);
  assert.equal((await a.ask({ t: "event" }, "event")).prize, undefined);
  console.log("boss ok");
  a.close(); b.close(); srv.kill();
  await new Promise((r) => setTimeout(r, 300));

  // tries: three a day
  srv = server(iso(Date.now() - 3600 * 1000));
  await new Promise((r) => srv.stdout.once("data", r));
  const c = phone("player-cccc", "Cyrus");
  await c.hello();
  for (let i = 0; i < 3; i++) {
    assert.equal((await c.ask({ t: "boss_start" }, "boss_go")).ok, true);
    await c.ask({ t: "boss_hit", dmg: 10 }, "boss_done");
  }
  assert.equal((await c.ask({ t: "boss_start" }, "boss_go")).why, "no_tries");
  // the boss lives: no prize can be taken while the event runs
  assert.equal((await c.ask({ t: "event_claim", id: 0 }, "event_claim")).ok, false);
  console.log("tries ok");
  c.close(); srv.kill();
  await new Promise((r) => setTimeout(r, 300));

  // Sunday of a boss week: nothing runs, the next event is the civilizations' week
  srv = server(iso(Date.now() - 3 * 24 * 3600 * 1000));
  await new Promise((r) => srv.stdout.once("data", r));
  const d = phone("player-dddd", "Dara");
  await d.hello();
  ev = await d.ask({ t: "event" }, "event");
  assert.equal(ev.active, false); assert.equal(ev.kind, "civ"); assert.ok(ev.starts_at > Date.now());
  assert.equal((await d.ask({ t: "boss_start" }, "boss_go")).why, "closed");
  console.log("schedule ok");
  d.close(); srv.kill();
  await new Promise((r) => setTimeout(r, 300));

  // the week after: the civilizations' war, an hour old
  srv = server(iso(Date.now() - 7 * 24 * 3600 * 1000 - 3600 * 1000));
  await new Promise((r) => srv.stdout.once("data", r));
  const e1 = phone("player-eeee", "Emad"), f1 = phone("player-ffff", "Faris");
  await e1.hello(); await f1.hello();
  ev = await e1.ask({ t: "event" }, "event");
  assert.equal(ev.active, true); assert.equal(ev.kind, "civ"); assert.equal(ev.civs.length, 10); assert.equal(ev.me.tries, 5);
  assert.equal((await e1.ask({ t: "civ_start", civ: "atlantis" }, "civ_go")).why, "bad_civ");
  let cgo = await e1.ask({ t: "civ_start", civ: "arabia" }, "civ_go");
  assert.equal(cgo.ok, true); assert.notEqual(cgo.foe, "arabia"); assert.equal(cgo.tries, 4);
  let cdone = await e1.ask({ t: "civ_end", won: true }, "civ_done");
  assert.equal(cdone.pts, 10); assert.equal(cdone.info.civs[0].id, "arabia"); assert.equal(cdone.info.me.pts, 10);
  // one result per started battle
  assert.equal((await e1.ask({ t: "civ_end", won: true }, "civ_done")).ok, false);
  // the side is fixed by the first battle
  cgo = await e1.ask({ t: "civ_start", civ: "sparta" }, "civ_go");
  assert.equal(cgo.civ, "arabia");
  assert.equal((await e1.ask({ t: "civ_end", won: false }, "civ_done")).pts, 2);
  // the other player fights for Sparta and is sent against the leaders
  cgo = await f1.ask({ t: "civ_start", civ: "sparta" }, "civ_go");
  assert.equal(cgo.foe, "arabia");
  cdone = await f1.ask({ t: "civ_end", won: true }, "civ_done");
  assert.deepEqual(cdone.info.civs.slice(0, 2).map((x) => [x.id, x.pts]), [["arabia", 12], ["sparta", 10]]);
  for (let i = 0; i < 3; i++) { await e1.ask({ t: "civ_start" }, "civ_go"); await e1.ask({ t: "civ_end", won: false }, "civ_done"); }
  assert.equal((await e1.ask({ t: "civ_start" }, "civ_go")).why, "no_tries");
  assert.equal((await e1.ask({ t: "event_claim", id: 1 }, "event_claim")).ok, false);
  console.log("civ ok");
  e1.close(); f1.close(); srv.kill();
}

main().then(() => { console.log("ALL EVENT TESTS PASSED"); process.exit(0); })
  .catch((e) => { console.error(e); process.exit(1); });
