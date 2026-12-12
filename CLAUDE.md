# Crown 96 (endless-banners)

2D strategy/adventure game with a duel phase. Engine: **Godot 4.5.1**, GDScript.
The player creates and names a character and grows it through endless stages,
collecting accessories, gear and weapons, choosing from unit types: knight,
infantry, spears, armored, shooters.

## Rules
- All in-game text stays in **English**.
- Work on a branch and open a pull request. Never push to `main`.
- Never read, print or move the Android upload keystore or any signing secret.
- Don't commit editor-only `.import` churn unless the asset itself changed.

## Studio tools (from Claude Code Game Studios, MIT, see `.claude/STUDIO_LICENSE`)
Only a subset was adopted. No hooks, statusline or settings were installed.

Agents in `.claude/agents/`: godot-specialist, godot-gdscript-specialist,
godot-shader-specialist, game-designer, systems-designer, economy-designer,
level-designer, gameplay-programmer, ui-programmer, ux-designer, qa-lead,
qa-tester, performance-analyst, creative-director.

Skills (slash commands): `/brainstorm`, `/quick-design`, `/design-review`,
`/balance-check`, `/scope-check`, `/code-review`, `/qa-plan`, `/smoke-check`,
`/bug-report`, `/playtest-report`, `/perf-profile`, `/ux-review`.

Design docs these skills write or read live under `design/` (e.g. `design/gdd/`).
