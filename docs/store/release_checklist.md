# Release checklist (Google Play)

Store prep only. The steps marked **Keith** need his accounts, keys or money and are not done from here.

## 1. Name (Keith)
- [ ] Pick the name (four checked candidates are in the audit chat). Then replace "Living Town" in `project.godot` (`config/name`), `export_presets.cfg` (`package/name`), the title screen, `docs/store/*` and the save folder name. Saves live under the app's user folder, which follows `config/name`, so moving old saves needs a one-time copy on first launch. Do that in the rename batch.
- [ ] Decide the package id **before the first upload**. Play never lets it change. It is now `com.keiphcodes.livingtown`; a name change is the last chance to pick, e.g. `com.keiphcodes.<newname>`.

## 2. Version
- `export_presets.cfg`: `version/code` must go up by one with every upload (now 3); `version/name` is what players see (now 1.2).
- Saves carry their own version (`SAVE_VERSION` in `sim/world.gd`, now 6). `tests/scenarios.gd` loads saves from the Dec 19 and Dec 22 builds on every run, so an update that breaks old saves fails the suite.

## 3. Signing
- The release keystore is outside the repo: `~/.livingtown_signing/livingtown-release.keystore`, alias `livingtown`, with its password in `~/.livingtown_signing/pass.txt`. It must never be committed.
- **Keith:** keep a copy of the keystore and its password somewhere safe off this machine (a password manager plus an offline copy). Losing it means you can't update the app without Play support resetting the upload key.
- In Play Console, turn on **Play App Signing**. Google holds the app signing key, and this keystore becomes the **upload key**.

## 4. Build format: Play needs an Android App Bundle (.aab), not an .apk
- Today's builds are .apk files, which is fine for testers installing by hand. Play only takes .aab for new apps.
- To make one: in the editor, Project > Install Android Build Template; set `gradle_build/use_gradle_build=true` and `gradle_build/export_format=1` (AAB) in the Android preset; install the Android SDK (build-tools, platform 35) and JDK 17 on the build machine; export.
- Target API level: Play requires new apps to target a recent Android version (API 35 at the time of writing). With the Gradle build, set `gradle_build/target_sdk=35` and test on a phone.
- Recheck Play's current target-API rule on the day you upload; it moves every year.

## 5. Store listing
- Texts: `docs/store/listing.md`.
- Privacy policy: `docs/store/privacy_policy.md`. Play needs it at a public web address. **Keith:** publish it, for example as a GitHub Pages page of this repo or a public gist, add your contact email, and paste the link into Play Console.
- Graphics: `docs/store/play_icon_512.png`, `docs/store/feature_graphic_1024x500.png`, and phone screenshots in `docs/store/screenshots/`.
- Data safety form and content rating: expected answers are in `listing.md`.

## 6. Testing track (Keith)
- A **new personal developer account** must run a **closed test with at least 12 testers opted in for 14 days in a row** before it can apply for production. You have 6 testers now, so 6 more are needed. Family, friends or a tester community all count, as long as they stay opted in the whole 14 days.
- Start with an internal test (up to 100 testers, no review wait) to check that the .aab installs, then open the closed test.
- The game has a **Speed meter** in Settings: ask testers to turn it on and send a screenshot from a busy town. That's how we learn the frame rate on real phones.

## 7. Before every upload
- [ ] All five suites pass (acceptance, scenarios, realism, stress, ui_smoke).
- [ ] `version/code` raised.
- [ ] Play on one real phone for 15 minutes: start a town, a life, save, quit, load.
