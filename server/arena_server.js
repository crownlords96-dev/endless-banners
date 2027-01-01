// Crown 96 online Arena server.
//
// One small Node.js program does everything the online Arena needs:
//   * matchmaking (ranked queue, opponents close in rank and power)
//   * friend challenges with a 4-digit code (never change rank)
//   * relays the live duel between the two phones (WebSocket)
//   * decides rounds and the winner, keeps every account's Rank
//   * the Competition: a points table that restarts every 6 days
//   * the weekend events (Friday + Saturday): the World Boss's shared health
//
// Storage is a JSON file (data/db.json) so the free test server needs no
// database. When the game moves to a paid server this file is the part to
// swap for a real database; the protocol stays the same.
//
// Run:  npm install && node arena_server.js
// Env:  PORT (8096), DATA_DIR (./data), SEASON_EPOCH (ISO date, first
//       competition start), VERIFY_TOKENS=1 (+ FIREBASE_PROJECT_ID, default
//       crown96-88dc3) to check Firebase sign-in tokens (firebase_token.js).

"use strict";
const http = require("http");
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const { WebSocketServer } = require("ws");

const PORT = parseInt(process.env.PORT || "8096", 10);
const DATA_DIR = process.env.DATA_DIR || path.join(__dirname, "data");
const DB_FILE = path.join(DATA_DIR, "db.json");
const PROTOCOL = 1;

// ---------------- ranks ----------------
// Rank points start at 1000. Each tier (but Crown) has divisions III, II, I.
const START_POINTS = 1000;
const TIERS = [
  ["Bronze", 0],
  ["Silver", 1100],
  ["Gold", 1250],
  ["Platinum", 1450],
  ["Diamond", 1700],
  ["Crown", 2000],
];
const K = 32; // how fast points move (Elo)

function tierOf(points) {
  let i = 0;
  for (let k = 0; k < TIERS.length; k++) if (points >= TIERS[k][1]) i = k;
  const [name, lo] = TIERS[i];
  if (i === TIERS.length - 1) return { tier: name, idx: i, div: 0, label: name };
  const hi = TIERS[i + 1][1];
  const step = (hi - lo) / 3;
  const div = 3 - Math.min(2, Math.floor((points - lo) / step)); // 3 = III (lowest)
  return { tier: name, idx: i, div, label: `${name} ${["", "I", "II", "III"][div]}` };
}

function eloDelta(me, opp, won) {
  const exp = 1 / (1 + Math.pow(10, (opp - me) / 400));
  return Math.round(K * ((won ? 1 : 0) - exp));
}

// ---------------- the competition (every 6 days) ----------------
const SEASON_MS = 6 * 24 * 3600 * 1000;
const SEASON_EPOCH = Date.parse(process.env.SEASON_EPOCH || "2026-12-16T20:00:00Z");
const WIN_PTS = 10;      // + 3 per tier the beaten player is above you
const LOSS_PTS = 2;      // taking part still counts a little
const SAME_FOE_CAP = 3;  // ranked wins over the same player that score, per competition
const MIN_GAMES = 5;     // "joined" reward needs this many duels in the competition
const BRACKETS = [       // reward brackets the game shows (rewards are set in the game)
  ["first", 1], ["second", 2], ["third", 3], ["top10", 10], ["top50", 50], ["top100", 100],
];

function seasonId(now = Date.now()) {
  return Math.floor((now - SEASON_EPOCH) / SEASON_MS);
}
function seasonEnds(id) {
  return SEASON_EPOCH + (id + 1) * SEASON_MS;
}
function bracketOf(place, games) {
  if (place) for (const [name, upto] of BRACKETS) if (place <= upto) return name;
  return games >= MIN_GAMES ? "joined" : "";
}

// ---------------- weekend events ----------------
// Every Friday and Saturday (Muscat time, UTC+4, the same two days for every
// player) one event runs, and the kinds take turns week by week:
//   boss  the World Boss: every player fights the same monster alone for a
//         minute, up to BOSS_TRIES times a day, and all the damage comes off
//         one shared health bar kept here
//   civ   the War of Civilizations (its own stage; the schedule knows it)
const WEEK_MS = 7 * 24 * 3600 * 1000;
const EVENT_MS = 2 * 24 * 3600 * 1000;
const DAY_MS = 24 * 3600 * 1000;
// Friday 25 Dec 2026 00:00 in Muscat
const EVENT_EPOCH = Date.parse(process.env.EVENT_EPOCH || "2026-12-24T20:00:00Z");
const EVENT_KINDS = ["boss", "civ"];
const BOSS_HP = parseInt(process.env.BOSS_HP || "20000", 10);
const BOSS_TRIES = 3;
const BOSS_FIGHT_MS = 60 * 1000;
const BOSS_MAX_HIT = parseInt(process.env.BOSS_MAX_HIT || "6000", 10);   // the most one fight may take off
const BOSS_TOP = 10;            // these many get the rare prize

function eventWeek(now = Date.now()) {
  return Math.floor((now - EVENT_EPOCH) / WEEK_MS);
}
function eventKind(week) {
  return EVENT_KINDS[((week % EVENT_KINDS.length) + EVENT_KINDS.length) % EVENT_KINDS.length];
}
function eventStarts(week) {
  return EVENT_EPOCH + week * WEEK_MS;
}
function eventActive(now = Date.now()) {
  return now - eventStarts(eventWeek(now)) < EVENT_MS;
}
function eventDay(now = Date.now()) {
  return Math.floor((now - EVENT_EPOCH) / DAY_MS);
}
function bossOf(week) {
  let e = db.events[week];
  if (!e) {
    e = db.events[week] = { hp: BOSS_HP, max: BOSS_HP, dead_at: 0, by: {} };
    for (const k of Object.keys(db.events)) if (Number(k) < week - 2) delete db.events[k];
    dirty = true;
  }
  return e;
}
// Civilization War: every battle won against a rival civilization scores for the player's
// own side; a player's side is fixed by his first battle of the week.
const CIV_IDS = ["spain", "china", "japan", "korea", "arabia", "ottomans", "byzantium", "sparta", "egypt", "scotland"];
const CIV_TRIES = 5, CIV_WIN = 10, CIV_LOSS = 2, CIV_FIGHT_MS = 8 * 60000;
function civOf(week) {
  let e = db.events[week];
  if (!e) {
    e = db.events[week] = { civs: {}, by: {} };
    for (const k of Object.keys(db.events)) if (Number(k) < week - 2) delete db.events[k];
    dirty = true;
  }
  if (!e.civs) e.civs = {};
  return e;
}
function civRows(e) {
  return CIV_IDS.map((id) => ({ id, pts: (e.civs || {})[id] || 0 }))
    .sort((a, b) => b.pts - a.pts || CIV_IDS.indexOf(a.id) - CIV_IDS.indexOf(b.id))
    .map((r, i) => ({ ...r, place: i + 1 }));
}
function civTriesLeft(e, uid, now = Date.now()) {
  const r = e.by[uid];
  return CIV_TRIES - (r && r.day === eventDay(now) ? r.tries : 0);
}
function civPrize(week, uid) {
  const e = db.events[week];
  const r = e && e.by[uid];
  if (!r || !(r.pts > 0)) return { id: week, kind: "civ", bracket: "" };
  const rows = civRows(e);
  const mine = rows.find((x) => x.id === r.civ);
  const place = mine ? mine.place : 0;
  // the winning side's fighters get the big prize, the next two a smaller one
  const bracket = place === 1 ? "civ_win" : place <= 3 ? "civ_top" : "civ_fought";
  return { id: week, kind: "civ", bracket, place, civ: r.civ, pts: r.pts };
}
function eventPrize(week, uid) {
  return eventKind(week) === "boss" ? bossPrize(week, uid) : civPrize(week, uid);
}
function bossRows(e) {
  return Object.entries(e.by).filter(([, r]) => r.dmg > 0)
    .map(([uid, r]) => ({ uid, name: r.name, civ: r.civ || "", dmg: r.dmg, at: r.at }))
    .sort((a, b) => b.dmg - a.dmg || a.at - b.at);
}
function bossTriesLeft(e, uid, now = Date.now()) {
  const r = e.by[uid];
  return BOSS_TRIES - ((r && r.day === eventDay(now)) ? r.tries : 0);
}
// What the Events page shows: this week's event (or the next one while none
// runs) and, for the boss, the shared bar, my damage and the top of the table.
function eventInfo(uid, now = Date.now()) {
  const week = eventWeek(now);
  const active = eventActive(now);
  const cur = active ? week : week + 1;
  const out = {
    t: "event", id: cur, kind: eventKind(cur), active, now,
    starts_at: eventStarts(cur), ends_at: eventStarts(cur) + EVENT_MS,
    next_kind: eventKind(cur + 1),
  };
  if (out.kind === "boss" && active) {
    const e = bossOf(cur);
    const rows = bossRows(e);
    const place = rows.findIndex((r) => r.uid === uid) + 1;
    out.boss = { hp: e.hp, max: e.max, dead: e.hp <= 0, players: rows.length };
    out.top = rows.slice(0, BOSS_TOP).map((r, i) => ({ place: i + 1, name: r.name, civ: r.civ, dmg: r.dmg, me: r.uid === uid }));
    out.me = { dmg: place ? rows[place - 1].dmg : 0, place, tries: bossTriesLeft(e, uid, now), of: BOSS_TRIES };
  }
  if (out.kind === "civ" && active) {
    const e = civOf(cur);
    const r = e.by[uid];
    out.civs = civRows(e);
    out.me = { civ: r ? r.civ : "", pts: r ? r.pts : 0, tries: civTriesLeft(e, uid, now), of: CIV_TRIES };
    out.score = { win: CIV_WIN, loss: CIV_LOSS };
  }
  // the last events' prizes, until they are taken (a running event pays only a fallen boss)
  for (const w of [week, week - 1, week - 2]) {
    if (!db.events[w]) continue;
    if (w === week && active && (eventKind(w) !== "boss" || db.events[w].hp > 0)) continue;
    const prize = eventPrize(w, uid);
    if (prize.bracket && !db.claimed[`ev${w}:${uid}`]) { out.prize = prize; break; }
  }
  return out;
}
function bossPrize(week, uid) {
  const e = db.events[week];
  if (!e) return { id: week, bracket: "" };
  const rows = bossRows(e);
  const place = rows.findIndex((r) => r.uid === uid) + 1;
  const dead = e.hp <= 0;
  // everyone who fought is paid when the boss fell; the top of the table gets the rare prize
  const bracket = !place ? "" : dead && place <= BOSS_TOP ? "top" : dead ? "kill" : "tried";
  return { id: week, bracket, place, dead, dmg: place ? rows[place - 1].dmg : 0 };
}

// ---------------- storage ----------------
let db = { players: {}, seasons: {}, claimed: {}, events: {} };
let dirty = false;
function loadDb() {
  try {
    db = JSON.parse(fs.readFileSync(DB_FILE, "utf8"));
    db.players = db.players || {};
    db.seasons = db.seasons || {};
    db.claimed = db.claimed || {};
    db.events = db.events || {};
  } catch (e) {
    if (e.code !== "ENOENT") console.error("db load failed, starting empty:", e.message);
  }
}
function saveDb() {
  if (!dirty) return;
  dirty = false;
  fs.mkdirSync(DATA_DIR, { recursive: true });
  const tmp = DB_FILE + ".tmp";
  fs.writeFileSync(tmp, JSON.stringify(db));
  fs.renameSync(tmp, DB_FILE);
}
function player(uid) {
  let p = db.players[uid];
  if (!p) {
    p = db.players[uid] = { rating: START_POINTS, w: 0, l: 0, name: "Hero", cls: "knight", lvl: 1 };
    dirty = true;
  }
  return p;
}
function seasonTable(id) {
  if (!db.seasons[id]) {
    db.seasons[id] = {};
    // keep only the last 3 competitions
    for (const k of Object.keys(db.seasons)) if (+k < id - 2) delete db.seasons[k];
    dirty = true;
  }
  return db.seasons[id];
}
function sortedTable(id) {
  const t = db.seasons[id] || {};
  return Object.entries(t)
    .map(([uid, r]) => ({ uid, ...r }))
    .sort((a, b) => b.pts - a.pts || b.w - a.w || (a.at || 0) - (b.at || 0));
}
function placeIn(id, uid) {
  const rows = sortedTable(id);
  const i = rows.findIndex((r) => r.uid === uid);
  return i < 0 ? 0 : i + 1;
}

function rankInfo(uid, extra = {}) {
  const p = player(uid);
  const t = tierOf(p.rating);
  const sid = seasonId();
  const row = (db.seasons[sid] || {})[uid];
  return {
    points: p.rating, tier: t.label, tier_idx: t.idx, div: t.div, w: p.w, l: p.l,
    season: { id: sid, ends_at: seasonEnds(sid), pts: row ? row.pts : 0, place: placeIn(sid, uid) },
    ...extra,
  };
}

// ---------------- sign-in check ----------------
// VERIFY_TOKENS=1: every phone must send its Firebase sign-in token (the game's
// anonymous Firebase account, scripts/social.gd) and the server takes the
// player id from the checked token, so nobody can play as someone else.
// The token is an RS256 JWT signed by Google; checked here with Node's crypto
// against Google's public certificates (no extra package needed).
const { checkFirebaseToken, FB_PROJECT } = require("./firebase_token");
const shop = require("./shop");   // web shop payments (Xsolla), see shop.js
const verifyToken = process.env.VERIFY_TOKENS === "1" ? (tok) => checkFirebaseToken(tok) : null;
if (verifyToken) console.log(`Firebase sign-in tokens are checked (project ${FB_PROJECT})`);

// ---------------- live state ----------------
const clients = new Map();   // uid -> client
const queue = [];            // clients waiting for a ranked match
const invites = new Map();   // code -> client
const matches = new Map();   // id -> match

function send(c, obj) {
  if (c && c.ws.readyState === 1) c.ws.send(JSON.stringify(obj));
}
function clean(s, n) {
  return String(s || "").replace(/[\u0000-\u001f]/g, "").slice(0, n);
}
function num(v, lo, hi, d) {
  const x = Number(v);
  return Number.isFinite(x) ? Math.max(lo, Math.min(hi, x)) : d;
}

// What the other phone needs to build this hero as its opponent.
// a small plain object from the client (look / gear), or {} if odd or too big
function small(o) {
  if (typeof o !== "object" || !o || Array.isArray(o)) return {};
  try { return JSON.stringify(o).length <= 1500 ? o : {}; } catch (e) { return {}; }
}

function heroCard(c) {
  const h = c.hero || {};
  return {
    uid: c.uid, name: c.name, cls: c.cls, lvl: c.lvl, power: c.power,
    rank: rankInfo(c.uid),
    hero: {
      hp: num(h.hp, 1, 1e7, 100), atk: num(h.atk, 1, 1e6, 10), def: num(h.def, 0, 1e6, 0),
      crit: num(h.crit, 0, 100, 5), cd: num(h.cd, 0, 1000, 50), el: clean(h.el, 12),
      look: small(h.look), gear: small(h.gear), cmdr: clean(h.cmdr, 32),
      sig: clean(h.sig, 48), wsk: clean(h.wsk, 32),
    },
  };
}

function leaveQueue(c) {
  const i = queue.indexOf(c);
  if (i >= 0) queue.splice(i, 1);
  c.queued_at = 0;
}
function dropInvite(c) {
  if (c.invite) invites.delete(c.invite);
  c.invite = "";
}

// ---------------- matchmaking ----------------
// Every second: pair the longest-waiting players whose rank points (and
// power) are close. The window widens the longer someone waits.
function matchmake() {
  const now = Date.now();
  queue.sort((a, b) => a.queued_at - b.queued_at);
  for (let i = 0; i < queue.length; i++) {
    const a = queue[i];
    const waitA = (now - a.queued_at) / 1000;
    let best = -1, bestScore = Infinity;
    for (let j = i + 1; j < queue.length; j++) {
      const b = queue[j];
      if (b.uid === a.uid || a.last_opp === b.uid && waitA < 20) continue;
      const wait = Math.max(waitA, (now - b.queued_at) / 1000);
      const ra = player(a.uid).rating, rb = player(b.uid).rating;
      const window = Math.min(1000, 100 + wait * 25);
      const pr = Math.max(a.power, b.power) / Math.max(1, Math.min(a.power, b.power));
      const powerOk = pr <= 1.25 + wait * 0.05;
      const diff = Math.abs(ra - rb);
      if (diff <= window && powerOk && diff < bestScore) {
        best = j;
        bestScore = diff;
      }
    }
    if (best >= 0) {
      const b = queue[best];
      queue.splice(best, 1);
      queue.splice(i, 1);
      i--;
      startMatch(a, b, true);
    }
  }
}

function startMatch(a, b, ranked) {
  leaveQueue(a); leaveQueue(b); dropInvite(a); dropInvite(b); teamUnqueue(a); teamUnqueue(b);
  const id = crypto.randomBytes(6).toString("hex");
  const m = {
    id, ranked, a, b, ready: new Set(), wins: { [a.uid]: 0, [b.uid]: 0 },
    rounds: {}, started: 0, created: Date.now(), over: false,
  };
  matches.set(id, m);
  a.match = m; b.match = m;
  a.last_opp = b.uid; b.last_opp = a.uid;
  const seed = crypto.randomInt(1, 2 ** 31 - 1);
  // "a" is the host: it decides a round that runs out of time
  send(a, { t: "match", id, ranked, host: true, seed, opp: heroCard(b) });
  send(b, { t: "match", id, ranked, host: false, seed, opp: heroCard(a) });
  console.log(`match ${id} ${ranked ? "ranked" : "friend"}: ${a.name} vs ${b.name}`);
}

function other(m, c) {
  return m.a === c ? m.b : m.a;
}

function endMatch(m, winner, reason) {
  if (m.over) return;
  m.over = true;
  matches.delete(m.id);
  const res = {};
  for (const c of [m.a, m.b]) res[c.uid] = { delta: 0, season_delta: 0 };
  if (m.ranked && winner) {
    const loser = other(m, winner);
    const pw = player(winner.uid), pl = player(loser.uid);
    const dw = Math.max(1, eloDelta(pw.rating, pl.rating, true));
    const dl = Math.min(-1, eloDelta(pl.rating, pw.rating, false));
    const tw = tierOf(pw.rating).idx, tl = tierOf(pl.rating).idx;
    pw.rating += dw; pw.w++;
    pl.rating = Math.max(0, pl.rating + dl); pl.l++;
    res[winner.uid].delta = dw;
    res[loser.uid].delta = dl;
    // competition points
    const sid = seasonId();
    const table = seasonTable(sid);
    const now = Date.now();
    for (const [c, p, won] of [[winner, pw, true], [loser, pl, false]]) {
      const row = table[c.uid] || (table[c.uid] = { pts: 0, w: 0, l: 0, vs: {} });
      row.name = p.name; row.cls = p.cls; row.lvl = p.lvl; row.at = now;
      let add = LOSS_PTS;
      if (won) {
        const n = (row.vs[loser.uid] || 0) + 1;
        row.vs[loser.uid] = n;
        add = n <= SAME_FOE_CAP ? WIN_PTS + 3 * Math.max(0, tl - tw) : 0;
        row.w++;
      } else row.l++;
      row.pts += add;
      res[c.uid].season_delta = add;
    }
    dirty = true;
  }
  // either player may ask for a rematch for 60 seconds
  for (const c of [m.a, m.b]) c.rematch = { with: other(m, c), ranked: m.ranked, until: Date.now() + 60000, want: false };
  for (const c of [m.a, m.b]) {
    c.match = null;
    send(c, {
      t: "end", id: m.id, ranked: m.ranked, reason,
      win: winner ? winner === c : null,
      rank: rankInfo(c.uid, res[c.uid]),
    });
  }
  console.log(`match ${m.id} over (${reason}): ${winner ? winner.name : "draw"}`);
}

// A round is over: the first report for a round number counts.
function decideRound(m, loser, r) {
  if (m.over || m.rounds[r]) return;
  const winner = other(m, loser);
  m.rounds[r] = winner.uid;
  m.wins[winner.uid]++;
  for (const c of [m.a, m.b]) send(c, { t: "round", r, loser: c === loser ? "me" : "you" });
  if (m.wins[winner.uid] >= 2) setTimeout(() => endMatch(m, winner, "ko"), 400);
}

// ---------------- messages ----------------
// ---------------- team battles (2 v 2, 4 v 4): free play, no rank ----------------
// A room has 2n places in two sides. Real players are spread over both sides and the
// empty places are computer fighters that the HOST phone plays (it also speaks for them).
// Every fighter's own phone decides when it falls; the room ends when one side is down
// or the clock runs out.
const TEAM_SIZES = [2, 4];
const TEAM_WAIT_MS = parseInt(process.env.TEAM_WAIT_MS || "20000", 10);  // then computers fill the room
const TEAM_MS = parseInt(process.env.TEAM_MS || "180000", 10);          // one round of three minutes
const TEAM_RELAY = new Set(["tst", "tact", "tfx", "temote"]);
const teamQueues = { 2: [], 4: [] };
const teams = new Map();     // id -> room

function teamUnqueue(c) {
  for (const n of TEAM_SIZES) {
    const i = teamQueues[n].indexOf(c);
    if (i >= 0) teamQueues[n].splice(i, 1);
  }
  c.tq_at = 0;
}
function teamHumans(r) { return r.slots.filter((s) => s.c); }
function teamSlot(r, c) { return r.slots.find((s) => s.c === c); }
function teamCast(r, obj, but) {
  for (const s of r.slots) if (s.c && s.c !== but) send(s.c, obj);
}
function cmdrOf(c) { return clean((c.hero || {}).cmdr, 32); }

// spread the players over the two sides: equal numbers, close power, and where it
// can be helped no commander twice on a side
function teamSides(n, list) {
  const sides = [[], []];
  const pw = (k) => sides[k].reduce((t, x) => t + (x.power || 0), 0);
  const dup = (k, c) => sides[k].some((x) => cmdrOf(x) && cmdrOf(x) === cmdrOf(c));
  for (const c of [...list].sort((a, b) => (b.power || 0) - (a.power || 0))) {
    let k = sides[0].length !== sides[1].length
      ? (sides[0].length < sides[1].length ? 0 : 1) : (pw(0) <= pw(1) ? 0 : 1);
    if (dup(k, c) && !dup(1 - k, c) && sides[1 - k].length <= sides[k].length) k = 1 - k;
    sides[k].push(c);
  }
  return sides;
}

function teamInfo(r, s) {
  return {
    t: "team_match", id: r.id, n: r.n, seed: r.seed, you: s.slot, host: r.host, time: TEAM_MS / 1000,
    slots: r.slots.map((x) => ({ slot: x.slot, side: x.side, bot: !x.c, dup: x.dup, card: x.card })),
  };
}

function teamStart(n, list) {
  for (const c of list) { leaveQueue(c); dropInvite(c); teamUnqueue(c); }
  const sides = teamSides(n, list);
  const r = {
    id: crypto.randomBytes(6).toString("hex"), n, slots: [], ready: new Set(), down: new Set(),
    created: Date.now(), started: 0, over: false, seed: crypto.randomInt(1, 2 ** 31 - 1), host: -1,
  };
  for (let k = 0; k < 2; k++) {
    for (let i = 0; i < n; i++) {
      const c = sides[k][i] || null;
      const dup = !!c && sides[k].slice(0, i).some((x) => cmdrOf(x) && cmdrOf(x) === cmdrOf(c));
      r.slots.push({ slot: k * n + i, side: k, c, card: c ? heroCard(c) : null, dup });
    }
  }
  r.host = teamHumans(r)[0].slot;
  teams.set(r.id, r);
  for (const s of teamHumans(r)) { s.c.team = r; send(s.c, teamInfo(r, s)); }
}

function teamMake() {
  const now = Date.now();
  for (const n of TEAM_SIZES) {
    const q = teamQueues[n];
    for (let i = q.length - 1; i >= 0; i--) {
      if (q[i].ws.readyState !== 1 || q[i].match || q[i].team) q.splice(i, 1);
    }
    while (q.length >= 2 * n) teamStart(n, q.splice(0, 2 * n));
    if (q.length && now - q[0].tq_at >= TEAM_WAIT_MS) teamStart(n, q.splice(0, q.length));
  }
}

function teamTryGo(r) {
  if (r.started || r.over) return;
  const h = teamHumans(r);
  if (!h.length || !h.every((s) => r.ready.has(s.c.uid))) return;
  r.started = Date.now();
  teamCast(r, { t: "team_go", id: r.id });
}

function teamEnd(r, side, reason) {
  if (r.over) return;
  r.over = true;
  teams.delete(r.id);
  for (const s of teamHumans(r)) {
    s.c.team = null;
    send(s.c, { t: "team_end", id: r.id, n: r.n, side, win: side === null ? null : s.side === side, reason });
  }
}
function teamAlive(r, k) { return r.slots.filter((s) => s.side === k && !r.down.has(s.slot)).length; }
function teamCheck(r) {
  for (const k of [0, 1]) if (teamAlive(r, k) === 0) return teamEnd(r, 1 - k, "ko");
}
// time is up: more fighters standing wins, then more health (the host's count), else a draw
function teamByCount(r, hp) {
  const a = teamAlive(r, 0), b = teamAlive(r, 1);
  if (a !== b) return teamEnd(r, a > b ? 0 : 1, "time");
  const h0 = hp ? num(hp[0], 0, 1e9, 0) : 0, h1 = hp ? num(hp[1], 0, 1e9, 0) : 0;
  teamEnd(r, h0 === h1 ? null : h0 > h1 ? 0 : 1, "time");
}

// a player goes: the computer takes that fighter over, the battle goes on for the rest
function teamLeave(c, reason) {
  teamUnqueue(c);
  const r = c.team;
  if (!r) return;
  const s = teamSlot(r, c);
  c.team = null;
  s.c = null;
  send(c, { t: "team_end", id: r.id, n: r.n, side: 1 - s.side, win: false, reason });
  const h = teamHumans(r);
  if (!h.length) { r.over = true; teams.delete(r.id); return; }
  if (r.host === s.slot) r.host = h[0].slot;
  teamCast(r, { t: "team_left", s: s.slot, host: r.host });
  teamTryGo(r);
}

// the slot a message speaks for: the sender's own, or (host only) a computer fighter
function teamFor(r, c, d) {
  const me = teamSlot(r, c);
  if (!Number.isInteger(d.s) || d.s === me.slot) return me.slot;
  return me.slot === r.host && r.slots[d.s] && !r.slots[d.s].c ? d.s : -1;   // -1: not yours to speak for
}

function teamMsg(c, d, now) {
  const r = c.team;
  if (r && TEAM_RELAY.has(d.t)) {
    d.s = teamFor(r, c, d);
    if (d.s >= 0) teamCast(r, d, c);
    return true;
  }
  switch (d.t) {
    case "team_find": {
      if (c.match || c.team) return true;
      const n = TEAM_SIZES.includes(d.n) ? d.n : 2;
      leaveQueue(c); dropInvite(c); teamUnqueue(c);
      c.tq_at = now;
      teamQueues[n].push(c);
      send(c, { t: "team_queued", n, waiting: teamQueues[n].length, need: 2 * n, wait: TEAM_WAIT_MS / 1000 });
      return true;
    }
    case "team_cancel":
      teamUnqueue(c);
      send(c, { t: "team_unqueued" });
      return true;
    case "team_ready":
      if (r && !r.started) { r.ready.add(c.uid); teamTryGo(r); }
      return true;
    case "team_down": {
      if (!r || !r.started || r.over) return true;
      const s = teamFor(r, c, d);
      if (s < 0 || r.down.has(s)) return true;
      r.down.add(s);
      teamCast(r, { t: "team_down", s });
      teamCheck(r);
      return true;
    }
    case "team_time":
      if (!r || !r.started || r.over || teamSlot(r, c).slot !== r.host) return true;
      if (now - r.started < TEAM_MS - 5000) return true;
      teamByCount(r, Array.isArray(d.hp) ? d.hp : null);
      return true;
    case "team_quit":
      if (r) teamLeave(c, "quit");
      return true;
  }
  return false;
}

const RELAY = new Set(["st", "act", "fx", "emote"]);

async function onMessage(c, raw) {
  let d;
  try {
    d = JSON.parse(raw);
  } catch {
    return;
  }
  if (!d || typeof d.t !== "string") return;
  // flood guard: 60 messages a second is far more than the game sends
  const now = Date.now();
  if (now - c.win_at > 1000) { c.win_at = now; c.win_n = 0; }
  if (++c.win_n > (c.team ? 300 : 60)) return;   // a team host also speaks for the computers

  if (d.t === "ping") return send(c, { t: "pong", c: d.c });
  if (d.t === "hello") return hello(c, d);
  if (!c.uid) return send(c, { t: "error", code: "hello_first" });

  if (teamMsg(c, d, now)) return;
  const m = c.match;
  if (m && RELAY.has(d.t)) {
    send(other(m, c), d);
    return;
  }
  switch (d.t) {
    case "queue":
      if (c.match || c.team) return;
      teamUnqueue(c);
      dropInvite(c);
      if (!queue.includes(c)) { c.queued_at = now; queue.push(c); }
      send(c, { t: "queued", players: clients.size });
      break;
    case "unqueue":
      leaveQueue(c);
      send(c, { t: "unqueued" });
      break;
    case "invite_create": {
      if (c.match) return;
      leaveQueue(c);
      dropInvite(c);
      let code;
      do code = String(crypto.randomInt(1000, 10000)); while (invites.has(code));
      invites.set(code, c);
      c.invite = code;
      send(c, { t: "invite", code });
      break;
    }
    case "invite_join": {
      const host = invites.get(clean(d.code, 4));
      if (!host || host === c || host.match) return send(c, { t: "error", code: "bad_code" });
      startMatch(host, c, false);
      break;
    }
    case "invite_cancel":
      dropInvite(c);
      break;
    case "ready":
      if (!m || m.started) return;
      m.ready.add(c.uid);
      if (m.ready.size === 2) {
        m.started = Date.now();
        for (const x of [m.a, m.b]) send(x, { t: "go" });
      }
      break;
    case "ko": {
      // d.loser: "me" = my hero fell; "you" = (host only) the clock gave the round to me
      if (!m || !m.started) return;
      const r = Math.floor(num(d.r, 1, 9, 1));
      if (d.loser === "me") decideRound(m, c, r);
      else if (d.loser === "you" && m.a === c) decideRound(m, m.b, r);
      break;
    }
    case "rematch": {
      const r = c.rematch;
      const o = r && r.with;
      if (!r || Date.now() > r.until || !o || clients.get(o.uid) !== o || o.match || c.match)
        return send(c, { t: "rematch_off" });
      r.want = true;
      if (o.rematch && o.rematch.with === c && o.rematch.want) {
        c.rematch = o.rematch = null;
        startMatch(o, c, r.ranked);
      } else send(o, { t: "rematch_ask", name: c.name });
      break;
    }
        case "quit":
      if (m) endMatch(m, other(m, c), "quit");
      break;
    case "rank":
      send(c, { t: "rank", rank: rankInfo(c.uid) });
      break;
    case "lb": {
      const sid = seasonId() - (d.which === "prev" ? 1 : 0);
      const rows = sortedTable(sid).slice(0, 100).map((r, i) => ({
        place: i + 1, name: r.name, cls: r.cls, lvl: r.lvl, pts: r.pts, w: r.w, l: r.l,
        tier: tierOf(player(r.uid).rating).label, me: r.uid === c.uid,
      }));
      const place = placeIn(sid, c.uid);
      const mine = (db.seasons[sid] || {})[c.uid];
      send(c, {
        t: "lb", which: d.which === "prev" ? "prev" : "cur", id: sid, ends_at: seasonEnds(sid), rows,
        me: { place, pts: mine ? mine.pts : 0, bracket: bracketOf(place, mine ? mine.w + mine.l : 0),
              claimed: !!db.claimed[`${sid}:${c.uid}`] },
      });
      break;
    }
    case "event":
      send(c, eventInfo(c.uid));
      break;
    case "boss_start": {
      // one of the day's tries is spent when the fight begins
      const week = eventWeek(now);
      if (!eventActive(now) || eventKind(week) !== "boss") return send(c, { t: "boss_go", ok: false, why: "closed" });
      const e = bossOf(week);
      if (e.hp <= 0) return send(c, { t: "boss_go", ok: false, why: "dead" });
      if (bossTriesLeft(e, c.uid, now) <= 0) return send(c, { t: "boss_go", ok: false, why: "no_tries" });
      const r = e.by[c.uid] || (e.by[c.uid] = { dmg: 0, name: c.name, at: now, day: -1, tries: 0 });
      if (r.day !== eventDay(now)) { r.day = eventDay(now); r.tries = 0; }
      r.tries += 1;
      r.name = c.name;
      // the fighter's civilization, shown as a crest beside the name in the table
      if (CIV_IDS.includes(d.civ)) r.civ = d.civ;
      c.boss_at = now;
      c.boss_week = week;
      dirty = true;
      send(c, { t: "boss_go", ok: true, secs: BOSS_FIGHT_MS / 1000, hp: e.hp, max: e.max, tries: BOSS_TRIES - r.tries });
      break;
    }
    case "boss_hit": {
      // the fight's whole damage, once, soon after a fight this server started
      const e = db.events[c.boss_week];
      if (!c.boss_at || !e || now - c.boss_at > BOSS_FIGHT_MS + 45000) return send(c, { t: "boss_done", ok: false });
      c.boss_at = 0;
      const dmg = Math.floor(num(d.dmg, 0, BOSS_MAX_HIT, 0));
      const took = Math.min(dmg, Math.max(0, e.hp));
      const r = e.by[c.uid];
      r.dmg += dmg;
      r.at = now;
      e.hp -= took;
      if (e.hp <= 0 && !e.dead_at) e.dead_at = now;
      dirty = true;
      send(c, { t: "boss_done", ok: true, dmg, killed: e.hp <= 0, info: eventInfo(c.uid, now) });
      break;
    }
    case "civ_start": {
      // one of the day's battles is spent when it begins; the first one fixes the side
      const week = eventWeek(now);
      if (!eventActive(now) || eventKind(week) !== "civ") return send(c, { t: "civ_go", ok: false, why: "closed" });
      const e = civOf(week);
      if (civTriesLeft(e, c.uid, now) <= 0) return send(c, { t: "civ_go", ok: false, why: "no_tries" });
      const want = String(d.civ || "");
      const r = e.by[c.uid] || (e.by[c.uid] = { pts: 0, name: c.name, civ: CIV_IDS.includes(want) ? want : "", at: now, day: -1, tries: 0 });
      if (!r.civ) { delete e.by[c.uid]; return send(c, { t: "civ_go", ok: false, why: "bad_civ" }); }
      if (r.day !== eventDay(now)) { r.day = eventDay(now); r.tries = 0; }
      r.tries += 1;
      r.name = c.name;
      // the rival: the strongest other side now, so the table's leaders are fought most
      const rivals = civRows(e).filter((x) => x.id !== r.civ);
      const lead = rivals.filter((x) => x.pts === rivals[0].pts);
      c.civ_at = now;
      c.civ_week = week;
      dirty = true;
      send(c, { t: "civ_go", ok: true, civ: r.civ, foe: lead[Math.floor(Math.random() * lead.length)].id, tries: CIV_TRIES - r.tries });
      break;
    }
    case "civ_end": {
      const e = db.events[c.civ_week];
      const r = e && e.by && e.by[c.uid];
      if (!c.civ_at || !r || now - c.civ_at > CIV_FIGHT_MS) return send(c, { t: "civ_done", ok: false });
      c.civ_at = 0;
      const pts = d.won === true ? CIV_WIN : CIV_LOSS;
      r.pts += pts;
      r.at = now;
      e.civs[r.civ] = (e.civs[r.civ] || 0) + pts;
      dirty = true;
      send(c, { t: "civ_done", ok: true, won: d.won === true, pts, info: eventInfo(c.uid, now) });
      break;
    }
    case "event_claim": {
      const prize = eventPrize(Math.floor(num(d.id, -1e6, 1e6, -1)), c.uid);
      const key = `ev${prize.id}:${c.uid}`;
      const open = prize.id === eventWeek(now) && eventActive(now) && !prize.dead;
      if (!prize.bracket || open || db.claimed[key]) return send(c, { t: "event_claim", ok: false });
      db.claimed[key] = now;
      dirty = true;
      send(c, { t: "event_claim", ok: true, ...prize });
      break;
    }
    case "claim": {
      // the reward of the competition that just ended (rewards live in the game)
      const sid = seasonId() - 1;
      const key = `${sid}:${c.uid}`;
      const mine = (db.seasons[sid] || {})[c.uid];
      const place = placeIn(sid, c.uid);
      const bracket = mine ? bracketOf(place, mine.w + mine.l) : "";
      if (!bracket || db.claimed[key]) return send(c, { t: "claim", ok: false });
      db.claimed[key] = Date.now();
      dirty = true;
      send(c, { t: "claim", ok: true, id: sid, place, bracket });
      break;
    }
  }
}

async function hello(c, d) {
  if (c.uid) return;
  if (d.v !== PROTOCOL) return send(c, { t: "error", code: "update_game" });
  let uid = clean(d.uid, 64);
  if (verifyToken) {
    try {
      uid = await verifyToken(String(d.token || ""));
    } catch {
      return send(c, { t: "error", code: "bad_token" });
    }
  }
  if (uid.length < 6) return send(c, { t: "error", code: "bad_uid" });
  const old = clients.get(uid);
  if (old && old !== c) {
    send(old, { t: "error", code: "signed_in_elsewhere" });
    old.ws.close();
  }
  c.uid = uid;
  c.name = clean(d.name, 16) || "Hero";
  c.cls = clean(d.cls, 12) || "knight";
  c.lvl = Math.floor(num(d.lvl, 1, 9999, 1));
  c.power = Math.floor(num(d.power, 1, 1e9, 1));
  c.hero = typeof d.hero === "object" && d.hero ? d.hero : {};
  clients.set(uid, c);
  const p = player(uid);
  p.name = c.name; p.cls = c.cls; p.lvl = c.lvl; p.seen = Date.now();
  dirty = true;
  send(c, { t: "welcome", rank: rankInfo(uid), online: clients.size, brackets: BRACKETS.map((b) => b[0]) });
}

function onClose(c) {
  teamLeave(c, "left");
  leaveQueue(c);
  dropInvite(c);
  if (c.match) endMatch(c.match, other(c.match, c), "left");
  if (c.uid && clients.get(c.uid) === c) clients.delete(c.uid);
}

// ---------------- start ----------------
loadDb();
const server = http.createServer((req, res) => {
  if (shop.handle(req, res)) return;
  if (req.url === "/arena/top") {
    // the competition's table for crownbot.app/champions.html: the same names the game's own
    // Competition page shows, without the account ids
    const sid = seasonId();
    res.writeHead(200, { "content-type": "application/json", "access-control-allow-origin": "*", "cache-control": "public, max-age=30" });
    res.end(JSON.stringify({
      id: sid, ends_at: seasonEnds(sid),
      rows: sortedTable(sid).slice(0, 20).map((r, i) => ({
        place: i + 1, name: r.name, pts: r.pts, w: r.w, l: r.l, tier: tierOf(player(r.uid).rating).label,
      })),
    }));
    return;
  }
  if (req.url === "/health") {
    res.writeHead(200, { "content-type": "application/json" });
    res.end(JSON.stringify({
      ok: true, players: clients.size, queue: queue.length, matches: matches.size,
      team_queue: teamQueues[2].length + teamQueues[4].length, team_rooms: teams.size,
      season: seasonId(), season_ends: new Date(seasonEnds(seasonId())).toISOString(),
      event: eventKind(eventWeek()), event_on: eventActive(), shop: shop.configured(),
    }));
    return;
  }
  res.writeHead(404);
  res.end();
});
const wss = new WebSocketServer({ server, maxPayload: 16 * 1024 });
wss.on("connection", (ws) => {
  const c = { ws, uid: "", match: null, queued_at: 0, invite: "", win_at: 0, win_n: 0, alive: true };
  ws.on("pong", () => (c.alive = true));
  ws.on("message", (raw) => onMessage(c, raw.toString()).catch((e) => console.error(e)));
  ws.on("close", () => onClose(c));
  ws.on("error", () => {});
  c.hb = setInterval(() => {
    if (!c.alive) return ws.terminate();
    c.alive = false;
    ws.ping();
  }, 10000);
  ws.on("close", () => clearInterval(c.hb));
});

setInterval(matchmake, 1000);
setInterval(teamMake, 500);
setInterval(saveDb, 10000);
// a match that never gets going, or runs far too long, is closed
setInterval(() => {
  const now = Date.now();
  for (const r of [...teams.values()]) {
    if (!r.started && now - r.created > 30000) {
      for (const s of teamHumans(r)) if (!r.ready.has(s.c.uid)) teamLeave(s.c, "no_show");
    } else if (r.started && now - r.started > TEAM_MS + 20000) {
      teamByCount(r, null);
    }
  }
  for (const m of [...matches.values()]) {
    if (!m.started && now - m.created > 30000) {
      const missing = [m.a, m.b].find((x) => !m.ready.has(x.uid));
      endMatch(m, missing ? other(m, missing) : null, "no_show");
    } else if (m.started && now - m.started > 7 * 60 * 1000) {
      const wa = m.wins[m.a.uid], wb = m.wins[m.b.uid];
      endMatch(m, wa === wb ? null : wa > wb ? m.a : m.b, "time");
    }
  }
}, 2000);
for (const sig of ["SIGINT", "SIGTERM"]) {
  process.on(sig, () => {
    dirty = true;
    saveDb();
    process.exit(0);
  });
}
server.listen(PORT, () => console.log(`Crown 96 Arena server on port ${PORT}, competition #${seasonId()}`));

