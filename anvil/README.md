# Trial by Anvil

A first-person bladesmithing competition game for Android phones (and any browser). You walk a 3D competition shop against three rival smiths; the lowest score each round goes home.

- **Round 1, forge (4:00 on the clock):** take a bar from the steel rack, put it in the forge and hold the bellows until it reaches forging heat (don't burn it), carry it to the anvil and swing the hammer yourself: press on the steel where it is wider than the chalk line, hold to raise the hammer and let go to strike (gold ring = perfect blow; overswing and you lose accuracy). Reheat as it cools, then bring it to critical heat and plunge it straight into the oil drum or the water trough. Present it at the judges' table.
- **Round 2, finish (2:40):** at the belt grinder, hold and slide the blade across the belt to grind even bevels; linger and it blues, so dunk it. Clamp it in the vise at the handle bench, fetch scales from the wood rack and drill three pins with a wandering drill.
- **Final:** at the test range, swipe fast across each target (rope, paper, gel, log, ham bone, steel drum, flex). Hardness, toughness, warp, stress and grind quality decide whether it cuts, rolls, chips or snaps.
- **Career:** nine blade challenges, four steels, tool upgrades bought with prize money, rivals who hammer away at their own stations and get better every episode. A gold marker always shows where to go next. Progress saves on the device.

Controls: on a phone, left thumb walks, right thumb looks, Use interacts. On a computer, WASD walks, drag looks, E uses, F pumps the bellows.

Built with Three.js (`three.min.js`, r128, bundled so the APK works offline). All models, textures and sounds are generated in code in `index.html`.

## Play

- Open `index.html` in a browser, or serve this folder (`python3 -m http.server`) and use "Add to Home screen" on Android to install it full screen and offline.

## Android APK

`.github/workflows/android.yml` wraps the game with Capacitor and builds a debug APK on every push that touches `anvil/`. Download it from the workflow run's **trial-by-anvil-apk** artifact, copy it to the phone and install it (allow installs from unknown sources).

To build locally you need Node 22, JDK 21 and the Android SDK:

```
npm install
npm run android
cd android && ./gradlew assembleDebug   # app/build/outputs/apk/debug/app-debug.apk
```
