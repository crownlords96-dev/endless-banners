# Chat and profiles: server setup (Firebase)

The game has world chat, private messages and player profiles. Until Firebase is
connected they run in **offline preview** (simulated players, nothing leaves the phone).
The game talks to Firebase over its REST API, so no Android/iOS plugin is needed.

## 1. Create the project (free "Spark" plan to start)
1. Open https://console.firebase.google.com with your Google account.
2. **Create a project** → name `crown96` → Google Analytics can stay off → Create.

## 2. Turn on anonymous sign-in
Build → **Authentication** → Get started → Sign-in method → **Anonymous** → Enable → Save.
(Each install gets its own account automatically, no email needed.)

## 3. Create the database
Build → **Firestore Database** → Create database → choose a location close to your players
(for example `me-central1` Doha / `europe-west1`) → start in **production mode**.

## 4. Paste the security rules
Firestore Database → **Rules** → replace everything with the contents of `firebase/firestore.rules` → **Publish**.

## 5. Auto-delete old messages (keeps the bill small)
Firestore Database → **TTL** (Time-to-live) → Create policy → collection group `messages`, field `exp`.
Messages are deleted about 7 days after they are sent.

## 5b. Index for "Delete my online data" (Google Play requires account deletion)
Firestore Database → **Indexes** → **Single field** → Add exemption → collection ID `messages`,
field path `from` → tick **Ascending** for *Collection group* scope → Save.
(Without it, deleting a player's own messages fails; the profile and account are still deleted.)
Paste the updated `firebase/firestore.rules` again too: it now allows players to delete their own data.

## 6. Send the two values
Project settings (gear icon) → General → **Project ID**, and under "Your apps" add a **Web app** (</> icon,
any nickname) to get the **apiKey**. They go into `scripts/social.gd`:

```gdscript
const FIREBASE_API_KEY := "AIza..."
const FIREBASE_PROJECT_ID := "crown96-xxxxx"
```

The web API key is meant to be public; `firestore.rules` protects the data.

## Costs
The free Spark plan covers about 50,000 reads and 20,000 writes a day. When the game grows,
switch to **Blaze** (pay as you go): about $0.03 per 100,000 reads and $0.09 per 100,000 writes.
Set a **budget alert** in Google Cloud billing when you do.

## Moderation
- In the game: bad words, links, emails and phone numbers are hidden; spam is rate limited
  (also enforced by the rules: one message every 1.5 s); players must accept the chat rules;
  players can **Report** and **Block**.
- In the console: Firestore → `reports` lists every report (reason, message, player id).
  To **ban** a player, create a document in collection `banned` with the player's id as the
  document ID (any field, e.g. `reason`). To delete a message, delete its document under
  `rooms/global/messages` or `dms/<pair>/messages`.
- Google Play: in Play Console → App content, answer the "User-generated content" questions.

## Testing locally (developers)
`firebase emulators:start --only auth,firestore --project demo-crown96`, then run the game with
`CROWN96_EMULATOR=127.0.0.1`. `tests/social_emulator_test.gd` is an end-to-end chat test.

## Account names (Dec 26)
Names are letters and numbers only and one player per name. The game keeps a paper per name in
`names/{name in small letters}`. Paste the updated `firebase/firestore.rules` again and **Publish**:
until then the game cannot check names and lets every name through.

## Account save (Dec 27)

Each signed-in account keeps the game's save on the server in `saves/<uid>`
(`data` = the save file text, `t` = unix time). Only the owner can read, write or
delete it (see `firebase/firestore.rules`: paste the file in Firebase console >
Firestore > Rules > Publish after every change).

- Sign in: the account's save comes to the phone (the phone's own save is set aside
  as `user://save_before_account.json`); a new account takes the phone's save.
- While playing: a changed save goes up every 90 s.
- Settings > Account > Sign out: saves first, then clears the phone. It refuses
  when the server cannot be reached.
- Settings > Account > Delete account: removes the save, profile, name, messages
  and the Firebase account.
- `LOGIN_GATE` in `scripts/main.gd` puts the sign-in screen in front of the game.
  It is off until Email/Password is enabled in Firebase Authentication.

Dev check: `godot --path . -- --acct-test [shot]` (offline pretend server, or with
`CROWN96_EMULATOR=127.0.0.1` against the local emulator) prints `ACCT ...`.
