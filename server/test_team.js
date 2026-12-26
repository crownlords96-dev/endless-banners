// Plays fake phones against a local Arena server in team rooms: a full 2 v 2 of four
// players, a 4 v 4 that computers fill, a player leaving, and the clock running out.
"use strict";
const { spawn } = require("child_process");
const fs = require("fs");
const os = require("os");
const path = require("path");
const WebSocket = require("ws");
const assert = require("assert");

const PORT = 18098;
const dir = fs.mkdtempSync(path.join(os.tmpdir(), "arena-team-"));
const srv = spawn(process.execPath, [path.join(__dirname, "arena_server.js")], {
  env: { ...process.env, PORT: String(PORT), DATA_DIR: dir, VERIFY_TOKENS: "0", TEAM_WAIT_MS: "700", TEAM_MS: "1000" },
  stdio: ["ignore", "pipe", "inherit"],
});

function phone(uid, name, power, cmdr) {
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
    uid, name,
    send: (o) => ws.send(JSON.stringify(o)),
    next: (t, ms = 5000) => new Promise((res, rej) => {
      const i = inbox.findIndex((x) => x.t === t);
      if (i >= 0) return res(inbox.splice(i, 1)[0]);
      const to = setTimeout(() => rej(new Error(`${uid}: no ${t}`)), ms);
      waiters.push({ t, res: (d) => { clearTimeout(to); res(d); } });
    }),
    none: (t) => assert.ok(!inbox.some((x) => x.t === t), `${uid}: unexpected ${t}`),
    flush: () => { inbox.length = 0; },
    close: () => ws.close(),
    open: new Promise((r) => ws.on("open", r)),
  };
  api.hello = async () => {
    await api.open;
    api.send({ t: "hello", v: 1, uid, name, cls: "knight", lvl: 10, power, hero: { hp: 500, atk: 40, def: 10, cmdr } });
    return api.next("welcome");
  };
  return api;
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function main() {
  await new Promise((r) => srv.stdout.once("data", r));
  const ps = [
    phone("team-aaaa", "Ali", 1000, "saladin"), phone("team-bbbb", "Badr", 1100, "saladin"),
    phone("team-cccc", "Cyrus", 900, "attila"), phone("team-dddd", "Dana", 1200, "attila"),
  ];
  for (const p of ps) await p.hello();

  // ---- a full 2 v 2 of four players ----
  for (const p of ps) p.send({ t: "team_find", n: 2 });
  assert.equal((await ps[0].next("team_queued")).need, 4);
  const ms = [];
  for (const p of ps) ms.push(await p.next("team_match"));
  assert.ok(ms.every((m) => m.id === ms[0].id && m.n === 2 && m.host === ms[0].host && m.slots.length === 4));
  assert.deepEqual(ms.map((m) => m.you).sort(), [0, 1, 2, 3]);
  assert.ok(ms[0].slots.every((s) => !s.bot && s.card.hero.atk === 40));
  for (const k of [0, 1]) {   // nobody's commander twice on a side
    const side = ms[0].slots.filter((s) => s.side === k);
    assert.equal(side.length, 2);
    assert.notEqual(side[0].card.hero.cmdr, side[1].card.hero.cmdr);
    assert.ok(side.every((s) => !s.dup));
  }
  const at = (slot) => ps[ms.findIndex((m) => m.you === slot)];
  for (const p of ps) p.send({ t: "team_ready" });
  for (const p of ps) await p.next("team_go");
  // what one fighter sends reaches the three others, marked with its place
  at(1).send({ t: "tst", x: 1.5, hp: 1, s: 3 });     // may not speak for another player: dropped
  at(1).send({ t: "tst", x: 1.5, hp: 444 });
  for (const k of [0, 2, 3]) {
    const st = await at(k).next("tst");
    assert.equal(st.s, 1); assert.equal(st.hp, 444);
  }
  at(1).none("tst");
  at(2).send({ t: "tact", a: "strike", to: 0 });
  assert.equal((await at(0).next("tact")).s, 2);
  // side 1 (places 2 and 3) falls: side 0 wins
  at(0).send({ t: "team_down", s: 3 });               // only the fighter itself may say so: dropped
  at(2).send({ t: "team_down" });
  assert.equal((await at(0).next("team_down")).s, 2);
  at(3).send({ t: "team_down" });
  for (const k of [0, 1, 2, 3]) {
    const e = await at(k).next("team_end");
    assert.equal(e.side, 0); assert.equal(e.win, k < 2); assert.equal(e.reason, "ko");
  }
  console.log("2 v 2 of four players ok");

  // ---- two players ask for 4 v 4: computers fill the room after the wait ----
  for (const p of ps) p.flush();
  const [a, b] = ps;
  a.send({ t: "team_find", n: 4 }); b.send({ t: "team_find", n: 4 });
  const ma = await a.next("team_match"), mb = await b.next("team_match");
  assert.equal(ma.slots.length, 8);
  assert.equal(ma.slots.filter((s) => s.bot).length, 6);
  assert.notEqual(ma.slots[ma.you].side, ma.slots[mb.you].side, "the two players face each other");
  const host = ma.you === ma.host ? a : b, guest = host === a ? b : a;
  const hm = host === a ? ma : mb, gm = host === a ? mb : ma;
  const bot = ma.slots.find((s) => s.bot).slot;
  a.send({ t: "team_ready" }); b.send({ t: "team_ready" });
  await a.next("team_go"); await b.next("team_go");
  host.send({ t: "tst", s: bot, hp: 77 });            // the host speaks for a computer fighter
  assert.equal((await guest.next("tst")).s, bot);
  guest.send({ t: "tst", s: bot, hp: 1 });            // a guest may not: dropped
  guest.send({ t: "tst", hp: 2 });
  const gs = await host.next("tst");
  assert.equal(gs.s, gm.you); assert.equal(gs.hp, 2);
  host.send({ t: "team_down", s: bot });
  assert.equal((await guest.next("team_down")).s, bot);
  // the host leaves: the guest becomes host and the fight goes on
  host.send({ t: "team_quit" });
  assert.equal((await host.next("team_end")).reason, "quit");
  const left = await guest.next("team_left");
  assert.equal(left.s, hm.you); assert.equal(left.host, gm.you);
  guest.send({ t: "team_down", s: hm.you });          // now it speaks for the fighter left behind
  await guest.next("team_down");
  // the clock: the guest's side has more fighters standing (its own side lost none)
  const bot_side = ma.slots[bot].side;
  guest.send({ t: "team_time", hp: [10, 10] });
  const te = await guest.next("team_end");
  assert.equal(te.reason, "time");
  const mine = gm.slots[gm.you].side;
  assert.equal(te.win, bot_side === mine ? null : true, "2 down on the other side (or one each = draw)");
  console.log("4 v 4 with computers, host leaving, clock ok");

  // ---- one player alone, then cancel; and a 1 v 1 queue takes a player out of the team queue ----
  for (const p of ps) p.flush();
  a.send({ t: "team_find", n: 2 });
  await a.next("team_queued");
  a.send({ t: "team_cancel" });
  await a.next("team_unqueued");
  await sleep(1000);
  a.none("team_match");
  b.send({ t: "team_find", n: 2 });
  const solo = await b.next("team_match");
  assert.equal(solo.slots.filter((s) => s.bot).length, 3);
  assert.equal(solo.host, solo.you);
  b.close();
  await sleep(200);
  const health = await (await fetch(`http://127.0.0.1:${PORT}/health`)).json();
  assert.equal(health.team_rooms, 0); assert.equal(health.team_queue, 0);
  console.log("alone, cancel, leaving ok");
  for (const p of ps) p.close();
}

main().then(() => { console.log("ALL TEAM SERVER TESTS PASSED"); srv.kill(); process.exit(0); })
  .catch((e) => { console.error(e); srv.kill(); process.exit(1); });
