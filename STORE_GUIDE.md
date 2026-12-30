# Publishing Crown 96

Google Play comes first. The project is already set up for the Apple App Store too, so iOS can follow
without changing the game.

## Part 1: Google Play

### 1. Developer account (once)
- Sign up at https://play.google.com/console with your Google account. The fee is **$25, paid once**.
- Google checks your identity (ID document, and a phone number and address).
- New **personal** accounts must run a **closed test with at least 12 testers for 14 days in a row**
  before Google lets you publish to everyone. Start this early. Organization accounts skip this rule
  but need a D-U-N-S number.

### 2. Upload key (once, on your own computer)
Google Play only accepts bundles signed with your private upload key. Make it yourself, so that only you
hold it. With Java installed (Android Studio includes it), run:

```
keytool -genkeypair -v -keystore upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000 -storetype pkcs12
```

Pick a strong password and **keep the file and password backed up**. With Play App Signing (the
default), Google holds the final signing key, and you can ask Google to reset a lost upload key.

### 3. Give the key to the build (once)
In GitHub open the repo, then **Settings > Secrets and variables > Actions > New repository secret**,
and add three secrets:

| Name | Value |
| --- | --- |
| `ANDROID_UPLOAD_KEYSTORE_B64` | the keystore as Base64 text (see below) |
| `ANDROID_UPLOAD_KEYSTORE_PASSWORD` | the password you chose |
| `ANDROID_UPLOAD_KEY_ALIAS` | `upload` |

To get the Base64 text:
- Windows (PowerShell): `[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload.keystore")) | Set-Clipboard`
- Mac: `base64 -i upload.keystore | pbcopy`

### 4. Build the bundle (.aab)
Either push a version tag such as `v0.1.0`, or open **Actions > Build and test > Run workflow** and tick
**play_release**. When it finishes, download `endless-banners-google-play-aab` from the run's
**Artifacts**. Every build gets a higher version code automatically, as Google Play requires.

### 5. Create the app in Play Console
1. **Create app**: name "Crown 96", type Game, Free.
2. Fill in **App content** (answers must match what the game really does):
   - **Privacy policy URL**: publish `PRIVACY_POLICY.md` on a public page (for example a free
     Google Sites page) and paste its link. Put your developer email in it.
   - **Ads**: "Yes, my app contains ads" only once AdMob is connected; while the game still shows
     the built-in test ad, answer "No".
   - **App access**: all features available without special access.
   - **Content rating**: fantasy violence, no blood; answer **Yes** to "users can interact /
     exchange messages" (chat). Expected rating: Teen / PEGI 12.
   - **Target audience**: 13-15, 16-17 and 18+ only (not under 13, because of open chat).
   - **Data safety**: data is collected: *User IDs* (anonymous Firebase ID), *Name* (hero name /
     profile), *Other user-generated content* (chat messages, bio); purpose: App functionality;
     encrypted in transit: Yes; users can request deletion: Yes (in-app button and by email).
     Add *Device or other IDs* (advertising) only after AdMob is added. Play Games and Billing are
     covered by Google.
   - **Delete account URL**: the same privacy policy page (section "Deleting your data").
3. **Store listing**: short and full description, 512x512 icon, 1024x500 feature graphic, and at least
   2 phone screenshots. These can be made from the game's own art.
4. **Testing > Closed testing**: upload the `.aab`, add 12 or more tester emails, and send them the
   opt-in link. After 14 days, apply for production access.
5. **Production**: upload the bundle, roll out, and wait for review (usually a few days).

The package name is `com.crown96.game`. It can't change after the first upload, so change it in
`export_presets.cfg` before then if you want a different one.

### 6. Style bundles and the Crown Treasury (in-app purchases)
The Style Shop and the Crown Treasury sell cosmetic bundles only (looks, no power). Until billing is connected it runs in
**test mode**: buying is free and only unlocks the bundle on that device.

To sell them for real money:
1. Play Console → **Setup → Payments profile**: create a merchant (payments) profile with your bank
   details. Google checks it; this can take a few days.
2. Upload at least one build (internal testing is enough) so the app can have products.
3. Play Console → your app → **Monetize → Products → In-app products** → create these one-time
   products with exactly these ids, set the price and activate them:
   | Product id | Name | Suggested price |
   |---|---|---|
   | `bundle_starter` | Starter Style Pack | $0.99 |
   | `bundle_royal` | Royal Bundle | $2.99 |
   | `bundle_shadow` | Shadow Bundle | $2.99 |
   | `bundle_frost` | Frost Lord Bundle | $2.99 |
   | `bundle_crown96` | Crown 96 Legendary Bundle | $4.99 |

   **Crown Treasury** (the official store, `scripts/treasury.gd`): 15 leaders (5 of them Ascendant
   champions with their own drawn hero, weapon and signature strike), 15 weapon finishes,
   15 weapon effects and 15 War Chests (leader + weapon + effect). Same kind of one-time products:
   | Product id | Name | Suggested price |
   |---|---|---|
   | `pack_ashkar` | Twin Reaper War Chest | $7.99 |
   | `pack_nox` | Void Lancer War Chest | $7.99 |
   | `pack_sable` | Crimson Eye War Chest | $7.99 |
   | `pack_morvane` | Pale Reaper War Chest | $7.99 |
   | `pack_tharok` | Sunhide War Chest | $7.99 |
   | `ldr_ashkar` | Ashkar the Twin Reaper | $4.99 |
   | `ldr_nox` | Nox the Void Lancer | $4.99 |
   | `ldr_sable` | Sable the Crimson Eye | $4.99 |
   | `ldr_morvane` | Morvane the Pale Reaper | $4.99 |
   | `ldr_tharok` | Tharok Sunhide | $4.99 |
   | `wsk_soulreaper` | Soulreaper Blade | $2.49 |
   | `wsk_starpiercer` | Starpiercer Glaive | $2.49 |
   | `wsk_eyeofruin` | Eye of Ruin Bow | $2.49 |
   | `wsk_gravebloom` | Gravebloom Lance | $2.49 |
   | `wsk_bonefang` | Bonefang Hammer | $2.49 |
   | `wfx_spirit` | Spirit Flame | $2.49 |
   | `wfx_comet` | Cyan Comet | $2.49 |
   | `wfx_bloodmoon` | Blood Moon | $2.49 |
   | `wfx_venom` | Venom Wisp | $2.49 |
   | `wfx_dunefury` | Dune Fury | $2.49 |
   | `pack_aldric` | Dawnbreaker War Chest | $4.99 |
   | `pack_valka` | Stormrider War Chest | $4.99 |
   | `pack_tariq` | Lionheart War Chest | $4.99 |
   | `pack_mei` | Jade Gate War Chest | $4.99 |
   | `pack_harun` | Sandstorm War Chest | $4.99 |
   | `pack_ingrid` | Frostspear War Chest | $4.99 |
   | `pack_saba` | Falcon-Eye War Chest | $4.99 |
   | `pack_rook` | Nightshade War Chest | $4.99 |
   | `pack_bastion` | Iron King War Chest | $4.99 |
   | `pack_obsidian` | Void Gate War Chest | $5.99 |
   | `ldr_aldric` | Aldric the Dawnbreaker | $2.99 |
   | `ldr_valka` | Valka Stormrider | $2.99 |
   | `ldr_tariq` | Tariq Lionheart | $2.99 |
   | `ldr_mei` | Mei of the Jade Gate | $2.99 |
   | `ldr_harun` | Harun the Sandstorm | $2.99 |
   | `ldr_ingrid` | Ingrid Frostspear | $2.99 |
   | `ldr_saba` | Saba Falcon-Eye | $2.99 |
   | `ldr_rook` | Rook Nightshade | $2.99 |
   | `ldr_bastion` | Bastion the Iron King | $2.99 |
   | `ldr_obsidian` | The Obsidian Warden | $3.99 |
   | `wsk_dawnbreaker` | Dawnbreaker Lance | $1.99 |
   | `wsk_stormcaller` | Stormcaller Lance | $1.99 |
   | `wsk_lionheart` | Lionheart Blade | $1.99 |
   | `wsk_jadeleaf` | Jadeleaf Sword | $1.99 |
   | `wsk_sandstorm` | Sandstorm Pike | $1.99 |
   | `wsk_glacier` | Glacier Spear | $1.99 |
   | `wsk_falconwing` | Falconwing Bow | $1.99 |
   | `wsk_nightshade` | Nightshade Bow | $1.99 |
   | `wsk_kingsforge` | Kingsforge Hammer | $1.99 |
   | `wsk_voidrock` | Voidrock Maul | $2.49 |
   | `wfx_solar` | Solar Flare | $1.49 |
   | `wfx_thunder` | Thunder Arc | $1.49 |
   | `wfx_ember` | Ember Trail | $1.49 |
   | `wfx_petals` | Jade Petals | $1.49 |
   | `wfx_desert` | Desert Wind | $1.49 |
   | `wfx_frost` | Frost Wake | $1.49 |
   | `wfx_feathers` | Wind Feathers | $1.49 |
   | `wfx_mist` | Shadow Mist | $1.49 |
   | `wfx_molten` | Molten Sparks | $1.49 |
   | `wfx_void` | Void Rift | $1.99 |
4. Add your Gmail as a **license tester** (Setup → License testing) so test purchases are not charged.
5. Tell Claude when this is done: the Google Play Billing plugin is then added to the Android export
   (`scripts/store.gd` → `Store.set_provider(...)`) and the shop shows the real local prices.

## Part 2: Apple App Store

No Mac is needed: GitHub's cloud Mac builds, signs and uploads the app.

### 1. What you need from Apple (once)
1. An **Apple Developer Program** membership (**$99 per year**). Enrol in the Apple Developer app on an
   iPhone or iPad, or at https://developer.apple.com/programs/enroll/. An individual's legal name is shown
   as the seller.
2. In https://developer.apple.com/account, **Identifiers > +**: register the App ID `com.crown96.game`.
3. In https://appstoreconnect.apple.com, **Apps > + > New App**: iOS, the same bundle id.
4. In App Store Connect, **Users and Access > Integrations > App Store Connect API**: make a **team key**
   with the **Admin** role (cloud signing refuses lower roles). The `.p8` file downloads only once: keep a
   private copy.

### 2. Give the key to the build (once)
In GitHub: **Settings > Secrets and variables > Actions**. Never put these in a chat or a commit.

| Secret | Value |
| --- | --- |
| `APPLE_TEAM_ID` | the 10-character Team ID (developer.apple.com, Membership details) |
| `APPLE_API_KEY_ID` | the key's Key ID |
| `APPLE_API_ISSUER_ID` | the Issuer ID above the list of keys |
| `APPLE_API_KEY_P8` | the whole text of the `.p8` file, with its BEGIN and END lines |

### 3. Send a build to TestFlight
**Actions > Build and test > Run workflow**, tick **ios_testflight**. To check only that the app compiles
(no secrets needed), tick **ios_project**. Install **TestFlight** on the iPhone or iPad and add yourself as
an internal tester in App Store Connect. A build stops working after 90 days.

### 4. Before the public release
- Real products through Apple's In-App Purchase (StoreKit): release builds refuse test purchases today.
- Ads: iPhone and iPad show no ad buttons until a real ad network is set (`Ads.offered`).
- Sign in with Apple beside Google sign-in, and account deletion inside the game.
- A demo account for the reviewer, and the arena server switched on during the review.
- Odds shown for every random item that real money can reach.
- Age rating: answer the violence questions for the blood and cut limbs honestly.
- Privacy answers that match PRIVACY_POLICY.md, screenshots for iPhone and iPad.
