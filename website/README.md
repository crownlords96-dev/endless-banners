# Crown 96 website (crownbot.app)

Plain pages, no build step needed to serve. English and Arabic on every page.

- `index.html`, `download.html`, `updates.html`: written by `python3 -I tools/website_public.py`.
  Change the words there. Update notes are in `updates.json` (newest first, `published: true` to show).
  Store links: `LINKS` in that script (empty = button shown but not linked).
- `account.html` (sign in, create, reset password, delete account): same Firebase project as the game.
- `terms.html`, `privacy.html` and `../PRIVACY_POLICY.md`: written by `python3 -I tools/website_pages.py`.
- `studio/`: Yahya's private marketing dashboard (marketing thread).
- `site.css` shared look, `site.js` language switch for `.l-en` / `.l-ar` blocks, `img/` screenshots.

Hosting: the `web-pages` job in `.github/workflows/build.yml` publishes this folder at the
Pages root, the game in a browser at `/play/` and the 3D Tools at `/studio3d/`.
Account page local test: Firebase emulator (auth 9099, firestore 8080, project
`demo-crown96`), serve this folder on localhost and open `account.html?emu=1`.

## Shop, support and admin (Dec 29 2026)
- `shop.html` + `shop.js` read `shop.json` (gem packs = the game's GEM_PACKS ids, offers = daily chests and supplies from scripts/offers.gd, `web_extra` %, featured
  bonus, `checkout` = payment page URL, empty until Xsolla is set up).
- `support.html` + `support.js`: tickets in Firestore `tickets/{id}` with `replies/`; guests get an
  anonymous account kept in this browser (`c96_guest`), one new ticket a minute (`trate/{uid}`).
- `admin.html` + `admin.js` (Arabic): opens only for accounts in `admins/{uid}`. Tickets (answer,
  close, delete), players (find by name or uid, ban/unban), chat reports, a letter to all (`mail/`).
- `fb.js`: shared Firebase REST helper (refreshes tokens, `?emu=1` on localhost uses the emulator).
- One-time setup in the Firebase console: publish `firebase/firestore.rules`; Authentication >
  Sign-in method: Email/Password and Anonymous on; Firestore > Data > collection `admins` >
  document id = your account id (shown on account.html when signed in), any field (e.g. `on: true`).

## Marketing studio (`studio/`)

`studio/index.html` is the owner's private marketing dashboard (posting schedule with captions,
followers, $100/month budget, launch checklist, account links). Not linked from the menus; `noindex`.

- Sign-in with a Crown 96 account (email + password, same Auth as `account.html`).
- Data: one Firestore paper `studio/{uid}` (`data` = JSON string). `firestore.rules` lets only
  accounts listed in `studio_owners/{uid}` read or write their own paper; nobody can add
  themselves there (create that document by hand in the Firebase console).
- A non-owner who signs in sees the `studio_owners/<uid>` path to create.
- The plan is imported from a JSON file in the Accounts tab (not stored in this public repo).
- Local test: emulator as above, open `studio/?emu=1`.
