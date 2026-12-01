# Trial by Anvil

A bladesmithing competition game for Android phones (and any browser). Four smiths, one forge, three rounds; the lowest score each round goes home.

- **Round 1, forge (2:30 on the clock):** pump the bellows to bring the steel into its forging heat without burning it, hammer it to the drawn profile with a timed power meter (cold strikes stress the steel), then bring it to critical heat and plunge it straight into oil or water. Water hardens more and cracks more.
- **Round 2, finish (1:40):** drag along the edge to grind even bevels; linger and the steel blues and loses its temper, so dunk it to cool. Pick handle scales and drill three pins.
- **Final:** the blade faces three proving tests for its type (rope, paper, gel, log, ham bone, steel drum, flex). Time each swing. Hardness, toughness, warp, stress and grind quality decide whether it cuts, rolls, chips or snaps.
- **Career:** nine blade challenges, four steels (1084, 5160, W2 with a hamon, pattern-welded), tool upgrades bought with prize money, and rivals who get better every episode. Progress saves on the device.

All graphics and sound are generated in code; the game is one file, `index.html`.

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
