// The website's event times (website/events.js) against the rules of the server and of the game.
"use strict";
process.env.TZ = "Asia/Muscat";
const assert = require("assert");
const fs = require("fs");
const path = require("path");
const R = path.join(__dirname, "..");
const read = (f) => fs.readFileSync(path.join(R, f), "utf8");
require(path.join(R, "website", "events.js"));
const { when, rules } = globalThis.C96Events;
const srv = read("server/arena_server.js"), wheel = read("scripts/wheel.gd");

assert.strictEqual(rules.WEEKEND, Date.parse(/EVENT_EPOCH \|\| "([^"]+)"/.exec(srv)[1]), "weekend start");
assert.deepStrictEqual(rules.KINDS, JSON.parse(/EVENT_KINDS = (\[.*?\])/.exec(srv)[1]), "turns of the weekend events");
assert.strictEqual(rules.COMP, Date.parse(/SEASON_EPOCH \|\| "([^"]+)"/.exec(srv)[1]), "competition start");
assert.ok(/SEASON_MS = 6 \* 24/.test(srv) && /EVENT_MS = 2 \* 24/.test(srv), "lengths");
assert.deepStrictEqual(rules.TURN, JSON.parse(/TURN := (\[.*?\])/.exec(wheel)[1]), "turns of the wheel");
assert.strictEqual(rules.WHEEL_DAY0, +/FIRST_DAY := (\d+)/.exec(wheel)[1], "first wheel");

const at = (s) => Date.parse(s + "+04:00"), iso = (ms) => new Date(ms + 4 * 3600000).toISOString().slice(0, 16);
const is = (id, now, from, to) => { const r = when(id, at(now)); assert.deepStrictEqual([iso(r.from), iso(r.to)], [from, to], id + " at " + now); return r; };
is("civ", "2027-01-01T05:00", "2027-01-01T00:00", "2027-01-03T00:00");
is("boss", "2027-01-01T05:00", "2027-01-08T00:00", "2027-01-10T00:00");
is("civ", "2027-01-03T00:00", "2027-01-15T00:00", "2027-01-17T00:00");
is("range", "2027-01-01T05:00", "2027-01-05T00:00", "2027-01-07T00:00");
is("range", "2027-01-06T23:59", "2027-01-05T00:00", "2027-01-07T00:00");
is("range", "2027-01-07T00:00", "2027-01-12T00:00", "2027-01-14T00:00");
assert.strictEqual(is("wheel", "2027-01-01T23:59", "2027-01-01T00:00", "2027-01-02T00:00").civ, "arabia");
assert.strictEqual(is("wheel", "2027-01-02T00:00", "2027-01-08T00:00", "2027-01-09T00:00").civ, "japan");
is("comp", "2027-01-01T05:00", "2026-12-29T00:00", "2027-01-04T00:00");
console.log("ALL SITE TESTS PASSED");
