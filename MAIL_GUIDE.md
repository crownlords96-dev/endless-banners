# Mail: how to send letters to players

The Mail page (round button beside Chat in the lobby) has three tabs:

* **Reports** – a report of every Arena duel, made by the game. Reports delete themselves after 7 days (newest 50 kept).
* **Updates** – news letters: what is new in a version, and what is coming soon.
* **Rewards** – any letter with a gift (gold, gems, items, Tavern keys). The player presses **Claim**; there is no time limit. **Read & Claim All** takes every reward at once. A letter with a gift waiting cannot be deleted.

## 1. Letters that ship with a new version
Add a letter to `scripts/mail_news.gd` (Claude does this with every update). Set `"ver"` to the version in `project.godot`; players get it once when they open the game on that version.

## 2. Letters sent from the server (no new version needed)
One time only: Firebase console → Firestore Database → **Rules** → paste `firebase/firestore.rules` → **Publish** (it now has a `mail` rule).

To send a letter: Firebase console → Firestore Database → **Data** → collection **`mail`** (create it the first time) → **Add document** (Auto-ID) → add these fields:

| field | type | example | needed |
|---|---|---|---|
| `title` | string | `Coming soon: Sparta!` | yes |
| `body` | string | `New civilization next week.\nGet ready!` (`\n` = new line) | yes |
| `t` | timestamp | now | yes (letters are sorted by it) |
| `cat` | string | `update` or `reward` | no (default `update`) |
| `from` | string | `Crown 96 Team` | no |
| `gold` | number | `1000` | no |
| `gems` | number | `50` | no |
| `items` | map | `xp_s: 3` (xp_s / xp_m / xp_l) | no |
| `keys` | map | `silver: 1` (wood / silver / gold / legend) | no |
| `del_days` | number | `14` – the letter deletes itself 14 days after it arrived | no |
| `until` | number (unix time) | stop sending after this time | no |
| `old_only` | boolean | `true` – only players whose hero was made before `t` (e.g. a sorry gift) | no |
| `off` | boolean | `true` – hide a letter you sent by mistake | no |

Players get new server letters within about 5 minutes while they are in the lobby (they must be online; the chat sign-in is used). Each letter reaches each player only once, even if they delete it.
