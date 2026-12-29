# Crown 96 website pages

Plain pages, no build step: `account.html` (sign in, create, reset password, delete
account), `terms.html`, `privacy.html`, shared `site.css`. English and Arabic on each page.

- The account page uses the same Firebase project as the game (Auth REST + Firestore REST).
- `terms.html`, `privacy.html` and `../PRIVACY_POLICY.md` are written by
  `python3 -I tools/website_pages.py`: change the words there.
- Local test: run the Firebase emulator (auth 9099, firestore 8080, project
  `demo-crown96`), serve this folder on localhost and open `account.html?emu=1`.
- Not hosted anywhere yet.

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
