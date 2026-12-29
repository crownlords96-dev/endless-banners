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
