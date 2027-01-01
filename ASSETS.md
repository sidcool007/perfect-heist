# Asset and licence register

> **Last verified against commit `2657496` (0.11.0).** Volatile facts here are owned by source or by the document named in `docs/SOURCE_OF_TRUTH.md`.

| Asset | Origin | Licence | Notes |
|---|---|---|---|
| All icons, board sprites, logo mask, app icon, splash, store graphics, title/board art | Authored in this repository (SVG strings in `src/ui/art.gd`, procedural drawing, `tools/make_brand.gd`) | Project's own | No third-party art |
| **Bebas Neue** (`assets/fonts/BebasNeue-Regular.ttf`) — used only for the logo wordmark since 0.11.0 | Dharma Type, via github.com/google/fonts `ofl/bebasneue` | SIL OFL 1.1 (`assets/fonts/OFL-BebasNeue.txt`) | May be bundled/embedded, including commercially; must keep the licence text; not sold standalone |
| **Barlow** Regular/Medium/SemiBold (`assets/fonts/Barlow-*.ttf`) | Jeremy Tribby, via github.com/google/fonts `ofl/barlow` | SIL OFL 1.1 (`assets/fonts/OFL-Barlow.txt`) | same |
| Sound effects and music | Generated procedurally by `src/app/synth.gd`, `sfx.gd`, `music.gd` | Project's own | No samples |
| Godot Engine 4.3 and export templates | godotengine.org | MIT (plus third-party notices in the engine) | Shipped inside the APK/AAB; **Godot's third-party licence notices should be surfaced in-app before store release (open item)** |
| Gradle/AndroidX libraries pulled by the AAB export | Maven Central / Google Maven | Apache-2.0 mostly | Inspect the generated AAB dependency list before release (open item) |

No real-world brands, people or trademarks are used. Provenance rule: nothing is added to the game without a row here.
