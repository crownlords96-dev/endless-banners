# Chat and profiles: server setup (Supabase)

The game has world chat, private messages and player profiles. Until a server is
connected they run in **offline preview** (simulated players, nothing leaves the phone).

## 1. Create the Supabase project (free)
1. Sign up at https://supabase.com (GitHub or email login).
2. **New project** → name `crown96`, pick a strong database password, region close to your players (e.g. Frankfurt or Mumbai for the Middle East).
3. Free plan is enough to start. Note: free projects pause after a week with no activity; upgrade to Pro (about $25/month) once the game is live.

## 2. Turn on anonymous sign-in
Authentication → Sign In / Providers → enable **Allow anonymous sign-ins**.
(Each install gets its own account automatically, no email needed.)

## 3. Create the tables
SQL Editor → New query → paste all of `supabase/schema.sql` → **Run**.

## 4. Connect the game
Project Settings → API (or "Data API"): copy the **Project URL** and the **anon / publishable key**
into `scripts/social.gd`:

```gdscript
const SUPABASE_URL := "https://xxxx.supabase.co"
const SUPABASE_ANON_KEY := "eyJ..."
```

The anon key is meant to be public; row level security in `schema.sql` protects the data.
Never put the `service_role` key in the game.

## Moderation
- In the game: bad words, links, emails and phone numbers are hidden; spam is rate limited;
  players can report and block. Players must accept the chat rules first.
- On the server: Table Editor → `reports` shows every report. To ban a player, add a row to
  `banned` with their `user_id` (leave `until` empty for permanent). To delete a message,
  delete its row in `messages`.
- Google Play requires this for apps with user chat: in Play Console, answer the
  "User-generated content" questions in App content and keep the reports table checked.
