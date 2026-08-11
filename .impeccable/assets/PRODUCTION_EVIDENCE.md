# Laundry Pets Production Asset Evidence

## Generation mode and identity chain

- Mode: OpenAI built-in `image_gen` only. No Image API CLI or model-native transparency path was used.
- Transparent character workflow: built-in generation/edit on flat `#ff00ff`, followed by the image-generation skill's `scripts/remove_chroma_key.py` helper with border auto-key sampling, soft matte, thresholds `12` and `220`, and despill.
- Master identity anchor: `.impeccable/assets/sources/tumble-settled-chroma.png`.
- `due` and `timing` were direct built-in edits of the settled anchor.
- `awaitingAction` and `celebrating` were direct edits of the settled anchor, then each received one targeted built-in correction using both the first state render and settled anchor as references.
- Onboarding and the default icon used the settled master as a built-in reference.
- Dark and tinted icons were built-in edits of the default icon master.
- Every final production PNG contains its exact final prompt in both PNG `Comment` and `Description` metadata. The same prompts live under `.impeccable/assets/prompts/` and byte-for-byte `cmp` checks passed after extraction.

## Deliverables

| Asset | Dimensions / mode | SHA-256 |
| --- | --- | --- |
| `tumble-settled.png` | 1254×1254 RGBA | `f989f358ca4b0d6ffb31d7b31fd1b263bb44d862b0bfa17fcfff9cfdfd96a51f` |
| `tumble-due.png` | 1254×1254 RGBA | `aec9e7780620227bc5faed8f273010ea8554708694cc1775edc220254e974588` |
| `tumble-timing.png` | 1254×1254 RGBA | `bffa9df9c1c5c09ace652c6bca8a64afcb11b46e468443ffd11142abb071f5b7` |
| `tumble-awaiting.png` | 1254×1254 RGBA | `64024fa921f2e3f64e9d232f30f81b0717f5a685565154328eb80757f9e331a0` |
| `tumble-celebrating.png` | 1254×1254 RGBA | `3a063cf2c1a663ee9a0189e63f882512c407b8f188594464a5130248b3afc0a2` |
| `textile-habitat.png` | 1254×1254 RGB | `eb6e66bb8a2be77673a12926d91cde154cc7bb658ba91af77fe776fd46a46705` |
| `onboarding-care.png` | 1024×1536 RGB | `0434f4a26765b5ae68572e412a169e67409181983d9cf7eee6a53b8f72119aaf` |
| `AppIcon-Default.png` | 1024×1024 RGB | `e7ff0e049d0b25981bffbdd264c0fe4cadb7d627e91faacb5f30d4b2304bb410` |
| `AppIcon-Dark.png` | 1024×1024 RGB | `e0b3739bec7d43ffd35f40deef18f6c388c86ee08b7dce01ab19566c3d4d8078` |
| `AppIcon-Tinted.png` | 1024×1024 RGB | `270b72d553da004746adedf0232d3ba5459317219cd3227359695712148c4139` |

Hashes include the embedded prompt and process metadata.

## Alpha validation

All five character files have an alpha channel, all four corner alpha values are `0`, and no visible magenta residual or partially transparent magenta fringe pixels were detected.

| Asset | Nonzero-alpha coverage | Opaque coverage | Partial pixels | Visible bounding box | Magenta residual / fringe |
| --- | ---: | ---: | ---: | --- | ---: |
| Awaiting | 40.67% | 40.49% | 2,939 | `[108, 279, 1196, 1021]` | 0 / 0 |
| Celebrating | 41.57% | 41.34% | 3,528 | `[106, 127, 1201, 1021]` | 0 / 0 |
| Due | 40.90% | 40.70% | 3,171 | `[110, 269, 1160, 1020]` | 0 / 0 |
| Settled | 41.30% | 41.06% | 3,773 | `[110, 269, 1154, 1019]` | 0 / 0 |
| Timing | 40.65% | 40.42% | 3,631 | `[110, 233, 1133, 1020]` | 0 / 0 |

The state bodies share a baseline within two pixels. Cue-bearing states naturally have taller visible bounds. The rendered body height is approximately 60% of the square rather than the bible's nominal 72%, leaving more transparent breathing room; UI integration should scale the whole family from the same frame rather than crop individual states.

## Targeted iteration record

- Awaiting iteration 1 raised an ear instead of the required small fold-nub. One targeted edit restored the ear and added one viewer-right mid-body nub. Both exact prompts and both chroma sources are retained.
- Celebrating iteration 1 omitted both fold-nubs. One targeted edit added two restrained mid-body nubs and preserved exactly three confetti shapes. Both exact prompts and both chroma sources are retained.
- The initial tinted icon had a subtle warm cast (`max RGB channel delta = 11`). One targeted built-in edit reduced the cast (`max delta = 8`) but did not make it mathematically neutral. A deterministic ImageMagick grayscale normalization was therefore applied to that generated result, producing RGB PNG data with `max channel delta = 0` across all 1,048,576 pixels. Geometry, luminance hierarchy, and texture were not creatively changed. The model prompt and post-process are embedded and recorded.

## Catalog and visual validation

- Every new `Contents.json` parses as JSON and points to an existing production PNG.
- The previous three duplicate JPEG app icons were removed and replaced by named default, dark, and tinted PNG variants.
- Unrestricted `xcrun actool` compilation for `iphonesimulator`, iOS 18.0, and the iPhone target completed without catalog warnings or errors and emitted `Assets.car`, `AppIcon60x60@2x.png`, `AppIcon76x76@2x~ipad.png`, and a partial Info.plist.
- `.impeccable/assets/validation/tumble-alpha-contact-sheet.png` was visually inspected on both cloud-white and deep-navy backgrounds.
- `.impeccable/assets/validation/app-icon-contact-sheet.png` was visually inspected at source scale.
- `.impeccable/assets/validation/app-icons-at-40px.png` was inspected after a true 40-pixel downsample; the silhouette, face, ear stripes, body stripes, sun, and cloud remain recognizable in all appearances.
- `.impeccable/assets/validation/supporting-art-contact-sheet.png` was inspected for character identity, edge-safe habitat composition, absence of baked-in text, and onboarding narrative clarity.

## Remaining integration risks

- Simulator integration has passed on the smallest and largest supported iPhones, including light, dark, Accessibility XXXL, timer, and adversarial long-content layouts; see `../../TESTING.md` for the current evidence.
- Fine terry detail may resolve differently on physical OLED and LCD displays than in desktop previews; the app icon was checked at 40 pixels, but a physical-device home-screen check remains advisable before submission.
- The onboarding art's native-title placement passed simulator inspection. Its clearest copy space remains near the top-center rather than uniformly across the entire upper third, so the same composition should be included in physical-device acceptance.
