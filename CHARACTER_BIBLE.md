# Laundry Pets Character Bible

## Character role

The Laundry Pet is a recurring laundry responsibility made tangible. It should feel like a well-made household object that quietly came alive: emotionally readable at a glance, appealing to adults, and never infantile or frantic.

The first release uses one canonical companion silhouette. A pet's personal identity comes from its user-chosen name, laundry category, care-weather scene, and accent treatment. This concentrates art quality and makes the app icon, onboarding, home, notifications, and celebrations feel like one brand.

## Canonical companion: Tumble

Tumble is a rounded soft sculpture made from a folded white terry towel.

- The body is a low, stable oval-bean shape: about 1.05 times wider than it is tall.
- Two short ears are formed from folded towel corners. They lean outward slightly and never read as a specific dog or rabbit breed.
- Two small navy embroidered oval eyes sit just above the vertical center.
- The mouth is a single short navy embroidered curve. No protruding tongue, oversized cheeks, eyelashes, or baby-animal proportions.
- Two woven sky-blue stripes wrap around the lower third of the body and continue onto the folded ears.
- A small blank navy fabric care tag sits low on one side. Text is never baked into the tag.
- Limbs are implied as small towel-fold nubs only when a pose needs them. The resting silhouette has no prominent arms or legs.

## Rendering language

- Matte, tactile, screen-printed soft-sculpture illustration with visible terry loops inside the silhouette.
- Crisp, authored outer contour with no flyaway fibers so the character remains legible at notification and icon sizes.
- Three-quarter frontal view at a consistent eye level.
- Limited color: cloud white, sky blue, deep navy, and only a trace of sun yellow in celebratory details.
- Soft form lighting is allowed on the character; glossy plastic, photoreal product photography, cinematic depth of field, and hard drop shadows are not.
- The character is isolated from the habitat so care weather and Dark Mode can change independently.

## Identity invariants

Every generated state must preserve:

1. Body proportions and viewpoint.
2. Folded-corner ear shape and placement.
3. Eye spacing, eye size, and embroidery style.
4. Two blue lower-body stripes and matching ear stripe language.
5. Blank navy side tag.
6. Terry-cloth material and limited palette.
7. Adult-charming emotional restraint.

No state may add clothing, a collar, a hat, speech bubble, words, human hands, laundry appliances, or a second character.

## Required states

### `settled`

Freshly cared for. Upright but relaxed, ears naturally open, small content smile, eyes gently bright. This is the default and empty-state anchor.

### `due`

Ready for care. Slightly rumpled body, one ear tipped a little lower, attentive neutral mouth, open eyes. Concern is mild and entirely recoverable; no tears, frown, dirt, illness, or pleading.

### `timing`

A routine is underway. Stable upright pose with both ear folds lifted slightly and a focused, patient expression. A tiny stitched sun-yellow dash may appear above one ear as an activity cue, but no appliance or bubbles are part of the character asset.

### `awaitingAction`

The timed step is complete and the user needs to move or confirm the laundry. One small fold-nub is raised, posture leans forward subtly, expression is alert and encouraging. No alarm marks or anxiety.

### `celebrating`

The routine is complete. Both fold-nubs lift, ears open, body rises slightly, and three small sun-yellow screen-print confetti shapes frame—but do not overlap—the silhouette. Joy is warm rather than manic.

## Framing and output

- Square source canvas.
- Character occupies roughly 72% of canvas height with consistent baseline and generous transparent padding.
- No cast shadow, floor plane, background scenery, watermark, or text.
- Production outputs are alpha PNGs at the highest built-in generation resolution available and are placed in named image sets in `LaundryPets/Assets.xcassets`.
- A flat `#ff00ff` chroma-key source is used for built-in generation and removed locally. The key color must not occur in the subject.

## App icon

The icon is a separate composed illustration, not a crop of a state asset. Tumble fills most of the square against the Domestic Weather Station world: saturated sky blue, a large sun-yellow disk, one cloud-white textile shape, and deep navy line work. No words, borders, rounded-square mask, laundry basket, paw print, or tiny details. The silhouette and face must remain recognizable at 40 points.

## Animation guidance

Raster states crossfade with a subtle vertical settle. The live timer may add a slow two-point breathing drift to `timing`; `celebrating` gets one short rise and return. Reduce Motion replaces spatial movement with opacity only. The character never loops continuously for decoration.
