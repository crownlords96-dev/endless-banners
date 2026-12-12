# Google Play Games: sign-in and cloud save

Each player's progress is kept in **their own Google account** (Play Games "Saved Games").
The game signs in by itself at launch (Play Games asks once on a new phone), uploads the hero
automatically, and when the account's cloud save has more progress than the phone it offers to
load it. There is no save code to share between players. The only data the game shows is the
Play Games display name: no email, no photo. If a player dismisses the sign-in, the Hero window
has a "Sign in with Google Play" button.

Until the steps below are done, the box runs in **test mode** (a fake "Test Player", the
"cloud" is a local file).

## Steps in Play Console (one time)
1. Play Console → **Crown 96** (`com.crown96.game`) → **Grow users → Play Games Services → Setup and management → Configuration**.
2. Choose **No, my game doesn't use Google APIs**, or pick the existing Google Cloud project **crown96-88dc3**
   (the Firebase project; this makes a later Firebase link easier) → **Create**.
3. **Properties** → turn **Saved Games ON** → Save.
4. **Credentials → Add credential → Android**:
   - Create the OAuth client in Google Cloud when asked (OAuth consent screen: External, app name Crown 96).
   - Package name `com.crown96.game`.
   - SHA-1: from Play Console → **Test and release → Setup → App signing** → "App signing key certificate" SHA-1.
     Add a second credential with the "Upload key certificate" SHA-1.
5. **Testers**: add your own Gmail so sign-in works before the game is published.
6. Copy the **Game ID** (the number at the top of the Configuration page) and send it to Claude.

## What Claude does with the Game ID
Sets `godot_play_game_services/game_id` in the **Android Play** export preset (`export_presets.cfg`).
The plugin is only built into Gradle builds with a Game ID, so the plain test APK is unchanged.
Sign-in can be tested from a Play **internal testing** build (signed by Google, so the SHA-1 matches).

## Plugin
`addons/GodotPlayGameServices` is godot-play-game-services v3.4.0 (MIT,
github.com/godot-sdk-integrations/godot-play-game-services), with one small patch in
`export_plugin.gd` (`_active()`) so it stays out of builds until configured.
