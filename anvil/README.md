# Trial by Anvil

A first-person bladesmithing competition game for Android phones (and any browser). You walk a 3D competition shop against three rival smiths; the lowest score each round goes home.

## Start screen and lobby

The game opens on the title art with one **Start** button. Start leads to the lobby: your smith stands behind the anvil with the forge glowing behind, and the menus sit around the edges: **Play** (mode, the big Play button, Resume), **Smith** (name, shirt, apron, skin and cap colours), **Workshop** (upgrades and steel) and **Career** (record, controls, reset).

## Tools are held by the handle

On a phone, the hammer, drill, profile grinder and welder are held by a handle under your thumb, and the working point sits a little above it, so your thumb never covers the spot you're aiming at. A grip ring and handle line show while you hold.

## The shop floor

All four smiths work side by side along the north wall: four gas forges in a row, each with its anvil in front, yours among the rivals'. The forges are small competition gas forges: an insulated steel box on a welded stand with three burners and brass valves on top, a glowing front opening, a bar rest and fire bricks. There is no blower. The burner valves run **full** (about 2,060°F) or **low** (about 1,600°F, for normalizing and hardening, so the thin tip doesn't race past the spine), and **bricking the back port** holds more heat (about 2,330°F at full, needed for forge welding). The forge's own mass means it takes a couple of minutes to settle after a change. The steel rack is on the west wall; the quench tanks, power hammer and second grinder are on the east side.

## The rounds

- **The rules for every round.** Before each round's countdown the host briefs you: tonight's blade, its specs (blade length, widest point, maximum spine thickness, handle and overall length), the round's stipulations and how the judges score it (spoken aloud where the device supports it). The same specs are chalked on the board on the wall beside your forge (walk up and tap Use to read the full sheet), and the **Rules** button in the top bar opens them any time, with your blade's current measurements next to each spec in green or red. Spine thickness counts: the judges mark you down if you leave it thicker than the rules say, or forge it far too thin.
- **Start of every round:** all four smiths stand at their own anvil, empty-handed (in round 2 your blade lies on your anvil). A 3-2-1 countdown, then the clock starts.
- **The rivals really work.** Each one walks the shop on its own path: takes a bar from the rack, heats it at its own forge until it's hot, hammers at its own anvil until it cools, uses the power hammer, queues for a free grinder, normalizes, heats for hardening and quenches in the oil drum; in round 2 it tempers in the oven, preps scales, grinds, sands, fits the handle and sharpens. Their bars glow by temperature and grow as they forge. Shared machines are used one at a time, by them and by you. If time runs out before a rival finishes a step, the judges score what they actually finished.

- **Round 1, forge (3 hours on the clock):** pick a bar off the rack. Every bar is stamped with its grade, and not all of them make a knife: mild steel (A36, 1018), 304 stainless and wrought iron never harden, cast iron shatters under the hammer, brass crumbles hot, copper is soft, and aluminium melts in the forge at about 1,080°F before it ever glows. Some episodes hand out a mystery material instead (leaf spring, bearing race, farrier's rasp, steel wire rope, railroad spike).
- **Forging moves steel, it never removes it.** The 8" × 1½" × ⅜" bar is 24 sections, each with its own length, width and thickness, and every blow keeps the volume (apart from a little scale). Flat blows thin the bar and push metal sideways and lengthways: the **cross-peen** across the bar or the **horn** draws it longer, the **peen along** the bar spreads it wider, the **hammer face** does a bit of both. Stand the bar **on edge** to narrow it (it thickens). **Flip** it or it bows; **turn it around**, **slide** it along the face, and work from **either side of the anvil**. Parts hanging off the anvil can't be struck. The **power hammer** flattens and draws out fast but imprecisely. You have to draw the bar out to the drawn length: a short blade can't be fixed later.
- **Removing steel happens only at the grinder:** profile to the chalk line (and cut the tip back if you drew it too long), then later the bevels.
- **The belt grinder works at real speed.** Profiling: the blade lies on the tool rest; drag sideways to slide it along the belt and push your finger up to press the edge in. Full pressure takes off about 1–2 mm a second, so you creep up on the line. Bevels: steady passes along the belt; a ⅜" bar takes dozens of passes, and lingering heats and blues the steel (dunk it). A magnified close-up shows exactly where the steel touches the belt: the edge, the belt and the chalk line from above while profiling, and the blade's cross-section with the bevel, edge thickness and a bevel-progress bar along the length while grinding and sharpening.
- **Flux** (borax) works on any steel above about 1,200°F: from the flux can on the side table by the forge, or from the forge menu while the steel is in the fire. It shields the steel from scale and is what makes forge welds take.
- **Fixing problems, the real way.** A crack can be **ground out** at the grinder if it isn't too deep, or **forge-welded**: flux it, bring it to welding heat (about 2,250°F) and strike right on the crack until it closes. A delaminated weld can be re-fluxed and re-welded. Even after heat treat you can still go back: taking a hardened blade back above critical in the forge **undoes the hardening** (and burns off a fitted handle), so you can fix it, then normalize, quench and temper again. The judges see a repaired crack and the tests are a little riskier for it.
- Steel wire rope needs both ends run shut on the **MIG welder**, then **flux** (borax, at the forge, in or out of the fire) and **forge welding** at 2,250–2,400°F before it can be shaped.
- Then **normalize** on the cooling rack, check critical with the **magnet**, quench in **oil or brine** and **file-test** it.
- **Round 2, finish (3 hours):** temper in the oven, grind bevels (thick stock takes longer), hand sand 120 → 600 grit, etch, clamp, choose scales, drill and pin the handle, and sharpen at 20°.
- **Final:** swipe fast across each target. Hardness, temper, toughness, warp, bow, thickness, grind and sharpness decide whether it cuts, rolls, chips or snaps.

## How realistic the heat is

Every one of the blade's 24 sections is simulated as a thin steel plate: it gains heat from the forge or loses it by radiation (emissivity 0.8) and convection from both faces, through its own thickness, using steel's specific heat including the spike at the magnetic transition near 1,414°F. Lying on the anvil or the power-hammer die pulls heat out faster, and heat conducts along the blade. The result, for a 1/4" bar:

| | in the game |
|---|---|
| Fresh 3/8" bar, forging heat 2,050 → 1,500°F in air | about 64 s |
| Cold bar to forging heat in a 2,300°F forge | about 90 s (1/4") |
| Reheat 1,600 → 1,950°F | about 20 s |
| Forging heat 2,000 → 1,600°F in air | about 29 s |
| Same, lying on the anvil | about 12 s |
| Thin tip (1/8") 2,000 → 1,600°F in air | about 15 s |

Thin sections lose heat 2–3× faster, so the tip goes dark first and overheats first. Heat treating with the blower off lets the forge settle near 1,575°F so the tip doesn't burn while the spine soaks.

## Game modes

**Fast-forward** is locked at the start of every competition and unlocks for that competition after watching one short ad. The ad is currently an in-house placeholder (a promo for Living Town); a real ad network such as AdMob can be plugged in at `playAd()` once an ad account exists.

- **Realistic:** the competition clock is real time, a full 3 hours per round, the same as heating, cooling and tempering. Holding **Wait** fast-forwards the steel and the clock together, exactly as real waiting would cost.
- **Quick match:** the clock runs 4.5× real time, about 40 minutes per round. Heating and cooling still happen at real speed.

An episode in progress saves itself every few seconds and when the app is closed. The title screen offers **Resume episode**, and the pause menu has **Save and exit**.

Steel data used (forging range, hardening range, as-quenched and tempered hardness): 1084 harden ~1,500°F, about 60–62 HRC tempered at 400°F; 5160 harden 1,500–1,525°F in oil, about 58.5–59.5 HRC at 375–400°F; 52100 harden 1,500–1,550°F in oil; W2 needs a fast quench; the Curie point is about 1,414°F. Sources: Knife Steel Nerds (heat treating 5160 and 52100, the magnet and austenitizing), HeatTreatBench and Pop's Knife Supplies tempering charts, and bladesmithing forum guidance on forging stop temperatures (about 1,600°F for carbon steel), forge-welding heat and flux.

Controls: on a phone, left thumb walks, right thumb looks, Use works a station, Blower and Wait are hold buttons. On a computer, WASD walks, drag looks, E uses, F is the blower, Q waits.

Built with Three.js (`three.min.js`, r128, bundled so the APK works offline). All models, textures and sounds are generated in code in `index.html`.

## Updates

The title screen shows the version. The website copy now always loads the newest version when online (the offline cache is only used without a connection), and the Android app no longer uses that cache at all: an old cache was what kept serving the previous version after updates.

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
