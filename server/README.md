# Crown 96 Arena server

The online Arena (players only): ranked matchmaking, friend challenges with a
4-digit code, the live duel relay, every account's Rank and the Competition
that restarts every 6 days. One Node.js program, `arena_server.js`; data in
`data/db.json`. The game side is `scripts/online.gd` (autoload `Online`).

## How a duel works

- Each phone runs its own duel. The other player's hero is the "foe" and moves
  from the network (about 15 updates a second: position, life, energy, guard).
- Each phone judges only its **own** hero's life. Blows from the other hero
  land if they reach your hero on your screen.
- When a hero falls, its phone sends `ko`. The server decides the round (the
  first report counts) and tells both phones, so they always agree. A round
  that runs out of time is decided by the host phone (the first one matched).
- Best of 3 rounds. Leaving or giving up = a loss.

## Ranks

Rank points start at 1000 and move like chess (Elo, K=32). Tiers: Bronze
(0), Silver (1100), Gold (1250), Platinum (1450), Diamond (1700), Crown
(2000); each tier but Crown has divisions III, II, I. Friend duels never move
rank.

## Competition (every 6 days)

Ranked win = 10 points (+3 for each tier the beaten player is above you),
ranked loss = 2. Only 3 wins over the same player count per competition. The
first one starts 2026-12-17 00:00 (UTC+4) (`SEASON_EPOCH`). Reward brackets:
1st, 2nd, 3rd, top 10, top 50, top 100, took part. The prizes are set in the
game (`Online.REWARDS`); the player claims last competition's reward from the
Competition page.

## Test on one PC

```
cd server && npm install && npm test          # the server's own test
node arena_server.js                          # then, in two other terminals:
CROWN96_OFFLINE=1 CROWN96_ARENA_URL=ws://127.0.0.1:8096 CROWN96_ARENA_UID=test-ali-0001 XDG_DATA_HOME=/tmp/a \
  godot --path .. -- --arena-duel Ali knight
CROWN96_OFFLINE=1 CROWN96_ARENA_URL=ws://127.0.0.1:8096 CROWN96_ARENA_UID=test-badr-0001 XDG_DATA_HOME=/tmp/b \
  godot --path .. -- --arena-duel Badr spears
```

Add `--arena3d cmdr=foe_saladin` to both lines to fight the duel in the 3D arena
(prints `ARENA3D ... done`; pictures `duel3d_<name>_1..4.png`). Two 3D copies on one
slow machine can hit the server's 7 minute match limit ("time").
Add `clocktest` as well to end each round on the clock (nobody fights, 6 second rounds).

Both copies make a hero, find each other, the bot fights, and each prints
`ARENA_DUEL ... done win=... rank=...`. (`XDG_DATA_HOME` keeps the two saves
apart on Linux.)

## Free test server (Oracle Cloud Always Free)

1. Sign up at oracle.com/cloud/free (a card is asked for to check identity; Always
   Free things are not charged). Pick a home region near the players, e.g.
   Jeddah or Dubai. The home region can't be changed later.
2. Create an instance: Ubuntu 24.04, shape VM.Standard.A1.Flex (Always Free),
   1 OCPU + 6 GB is plenty. Save the SSH key it gives you.
3. In the instance's subnet, Security List: add Ingress rules for TCP 80 and
   443 from 0.0.0.0/0.
4. SSH in and run: `curl -fsSL https://raw.githubusercontent.com/crownlords96-dev/endless-banners/main/server/setup_server.sh | bash`
5. It prints `wss://<ip>.sslip.io`. Put that in `scripts/online.gd`
   (`ARENA_URL`) and build the game.

Check it any time: `https://<ip>.sslip.io/health` shows players online,
queue, matches and the competition number.

Sign-in check: `setup_server.sh` turns on `VERIFY_TOKENS=1`
(`FIREBASE_PROJECT_ID=crown96-88dc3`). Each phone sends the token of its
anonymous Firebase account (the same one the chat uses) and the server takes
the player id from the checked token, so nobody can play as another account.
The check needs no extra package (`firebase_token.js`, Google's public keys).
To switch it off for a test: `sudo systemctl edit crown96-arena`, set
`Environment=VERIFY_TOKENS=0`, then `sudo systemctl restart crown96-arena`.
Local tests on one PC run without it (the copies have no Firebase account).

## Later: the paid server

Same program, bigger machine. Swap the JSON file for a database (Postgres or
Firestore) when there are many players: only `loadDb/saveDb/player/seasonTable`
touch storage.

## Weekend events

Friday + Saturday (Muscat time), one kind a week in turn: World Boss, then Civilization War
(`EVENT_EPOCH`, default 2026-12-24T20:00Z = the first boss Friday). The World Boss has one
health bar for all players (`BOSS_HP`, default 20000 while testing; `BOSS_MAX_HIT` caps one
fight). Messages: `event` (schedule, bar, top table), `boss_start` (spends one of 3 tries a
day), `boss_hit {dmg}` (once per started fight), `event_claim {id}`. Test: `node test_event.js`.
Game dev test: start the server with `PORT=8097 VERIFY_TOKENS=0`, then run the game with
`CROWN96_ARENA_URL=ws://127.0.0.1:8097 CROWN96_ARENA_UID=test-yahya-0001 -- --event-test`.
Civilization War weeks: `civ_start {civ}` (5 battles a day, the first fixes the side; the
reply names the rival side) and `civ_end {won}` (10 points for a win, 2 for a defeat).
For a war week in a local test, set `EVENT_EPOCH` to eight days ago.

## Team battles (2 v 2, 4 v 4)

Free play, no Rank. `team_find {n}` (n = 2 or 4) queues a player; a room starts as soon as
2n players wait, or after `TEAM_WAIT_MS` (default 20 s) with whoever is there, and computer
fighters take the empty places. `team_match` tells every phone the room: `slots` (place,
side, `bot`, the player's hero card), `you`, `host`, `seed`, `time`. Players are spread over
both sides by power and, where possible, no commander stands twice on a side (`dup` marks a
place the game should give another commander). The HOST phone plays the computer fighters
and may speak for them (`s` = their place). `team_ready` from every player gives `team_go`.
`tst` / `tact` / `tfx` / `temote` go to everyone else in the room, stamped with the
sender's place. `team_down` (your own fall, or the host for a computer) is told to all; a
side with nobody standing loses (`team_end {side, win, reason}`). `team_time {hp:[a,b]}`
from the host ends the round after `TEAM_MS` (3 minutes): more fighters standing, then more
health, else a draw. A player who leaves (`team_quit` or a lost connection) is replaced by
a computer and, if it was the host, another phone becomes host (`team_left {s, host}`).
Test: `node test_team.js`.
Game dev test with two copies (computers fill the other two places): start the server with
`PORT=8097 VERIFY_TOKENS=0 TEAM_WAIT_MS=4000 TEAM_MS=45000`, then twice, with another name
and `CROWN96_ARENA_UID`: `CROWN96_OFFLINE=1 CROWN96_ARENA_URL=ws://127.0.0.1:8097
CROWN96_ARENA_UID=test-<name>-0001 godot --path . -- --arena-duel <name> knight team=2`
(prints `TEAMNET ...`).

## Web shop payments (Xsolla)

`shop.js` adds two web addresses to this server for the gem shop on crownbot.app:

- `POST /shop/token`: the shop page sends the pack and the player's Firebase sign-in token;
  the server asks Xsolla for a payment window for that player and pack and returns its link.
- `POST /xsolla/webhook`: Xsolla's webhook URL. `order_paid` writes one letter with the gems to
  Firestore `inbox/<uid>/items/x<order id>`; the game's Mail page shows it with Claim
  (`Mail.fetch_own`) and marks it `got`.

Settings on the server host (Render > Environment), never in the repository:
`XSOLLA_PROJECT_ID`, `XSOLLA_API_KEY`, `XSOLLA_WEBHOOK_SECRET`, `XSOLLA_SANDBOX=1` while testing,
and `FIREBASE_SA` (Firebase console > Project settings > Service accounts > Generate new private key:
paste the whole file as the value). In Xsolla: create the six items with SKUs `gems_1`..`gems_6`
(prices from `website/shop.json`), and set the webhook URL to
`https://crown96-arena.onrender.com/xsolla/webhook`. `/health` shows `"shop": true` once all are set.
The packs and the 10% web extra are in `shop.js` and must match `website/shop.json` (`npm test` checks).
