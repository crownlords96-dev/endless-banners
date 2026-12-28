# Crown 96 website pages

Plain pages, no build step: `account.html` (sign in, create, reset password, delete
account), `terms.html`, `privacy.html`, shared `site.css`. English and Arabic on each page.

- The account page uses the same Firebase project as the game (Auth REST + Firestore REST).
- `terms.html`, `privacy.html` and `../PRIVACY_POLICY.md` are written by
  `python3 -I tools/website_pages.py`: change the words there.
- Local test: run the Firebase emulator (auth 9099, firestore 8080, project
  `demo-crown96`), serve this folder on localhost and open `account.html?emu=1`.
- Not hosted anywhere yet.
