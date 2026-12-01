# Trial by Anvil

A first-person bladesmithing competition game for Android phones (and any browser). You walk a 3D competition shop against three rival smiths; the lowest score each round goes home.

## The rounds

- **Round 1, forge (3 hours on the clock):** take a bar from the steel rack, or tonight's mystery material from the crate (leaf spring, bearing race, farrier's rasp, steel wire rope, railroad spike). Bring it to forging heat with the blower and draw it out on the **power hammer** (fast, imprecise) or by hand on the **anvil** (press where the steel sticks out past the chalk line, hold to raise the hammer, let go to strike). Hand forging a blade takes on the order of 150 blows over many heats. Wire rope has to be **fluxed and forge-welded** at 2,250–2,400°F first; blows below welding heat leave cold shuts, and unwelded layers delaminate in the quench. Rasp teeth must be forged out. Then **profile it to the line on the belt grinder**, **normalize** (heat past non-magnetic, air-cool to black on the cooling rack), check critical with the **magnet**, quench in **oil or brine** and **file-test** it.
- **Round 2, finish (3 hours):** **temper** in the oven (350–500°F, one hour per cycle; hardness follows published tempering charts), grind the **bevels** (linger and the steel blues), **hand sand** 120 → 600 grit, **etch** in ferric chloride (pattern-welded steel and cable show their layers, W2 shows its hamon), clamp it, take scales from the wood rack, **drill and pin** the handle, and **sharpen** at a 20° edge.
- **Final:** at the test range, swipe fast across each target (rope, paper, gel, log, ham bone, steel drum, flex). Hardness (HRC), the temper, toughness, warp, stress, grain, grind and sharpness decide whether it cuts, rolls, chips or snaps. An untempered blade is glass-hard and usually breaks.

## How realistic the heat is

Every one of the blade's 24 sections is simulated as a thin steel plate: it gains heat from the forge or loses it by radiation (emissivity 0.8) and convection from both faces, through its own thickness, using steel's specific heat including the spike at the magnetic transition near 1,414°F. Lying on the anvil or the power-hammer die pulls heat out faster, and heat conducts along the blade. The result, for a 1/4" bar:

| | in the game |
|---|---|
| Cold bar to forging heat in a 2,300°F forge | about 90 s |
| Reheat 1,600 → 1,950°F | about 20 s |
| Forging heat 2,000 → 1,600°F in air | about 29 s |
| Same, lying on the anvil | about 12 s |
| Thin tip (1/8") 2,000 → 1,600°F in air | about 15 s |

Thin sections lose heat 2–3× faster, so the tip goes dark first and overheats first. Heat treating with the blower off lets the forge settle near 1,575°F so the tip doesn't burn while the spine soaks.

## Game modes

- **Realistic:** the competition clock is real time, a full 3 hours per round, the same as heating, cooling and tempering. Holding **Wait** fast-forwards the steel and the clock together, exactly as real waiting would cost.
- **Quick match:** the clock runs 4.5× real time, about 40 minutes per round. Heating and cooling still happen at real speed.

An episode in progress saves itself every few seconds and when the app is closed. The title screen offers **Resume episode**, and the pause menu has **Save and exit**.

Steel data used (forging range, hardening range, as-quenched and tempered hardness): 1084 harden ~1,500°F, about 60–62 HRC tempered at 400°F; 5160 harden 1,500–1,525°F in oil, about 58.5–59.5 HRC at 375–400°F; 52100 harden 1,500–1,550°F in oil; W2 needs a fast quench; the Curie point is about 1,414°F. Sources: Knife Steel Nerds (heat treating 5160 and 52100, the magnet and austenitizing), HeatTreatBench and Pop's Knife Supplies tempering charts, and bladesmithing forum guidance on forging stop temperatures (about 1,600°F for carbon steel), forge-welding heat and flux.

Controls: on a phone, left thumb walks, right thumb looks, Use works a station, Blower and Wait are hold buttons. On a computer, WASD walks, drag looks, E uses, F is the blower, Q waits.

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
