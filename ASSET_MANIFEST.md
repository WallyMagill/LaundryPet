# Laundry Pets Production Asset Manifest

| Asset | Intended use | Source format | Production path | Status |
| --- | --- | --- | --- | --- |
| Tumble — settled | Home hero, onboarding completion, empty state | Generated square chroma-key PNG | `LaundryPets/Assets.xcassets/Characters/TumbleSettled.imageset/tumble-settled.png` | Produced + validated |
| Tumble — due | Home hero when routine is due | Generated square chroma-key PNG | `LaundryPets/Assets.xcassets/Characters/TumbleDue.imageset/tumble-due.png` | Produced + validated |
| Tumble — timing | Home hero during a timed stage | Generated square chroma-key PNG | `LaundryPets/Assets.xcassets/Characters/TumbleTiming.imageset/tumble-timing.png` | Produced + validated |
| Tumble — awaiting action | Home hero when physical action is needed | Generated square chroma-key PNG | `LaundryPets/Assets.xcassets/Characters/TumbleAwaiting.imageset/tumble-awaiting.png` | Produced + validated after one targeted pose correction |
| Tumble — celebrating | Completion transition | Generated square chroma-key PNG | `LaundryPets/Assets.xcassets/Characters/TumbleCelebrating.imageset/tumble-celebrating.png` | Produced + validated after one targeted pose correction |
| Textile habitat | Repeating visual texture inside home illustration layers | Generated seamless or edge-safe raster | `LaundryPets/Assets.xcassets/Illustrations/TextileHabitat.imageset/textile-habitat.png` | Produced + validated as edge-safe |
| Onboarding care scene | First onboarding screen | Generated portrait raster with semantic text kept in code | `LaundryPets/Assets.xcassets/Illustrations/OnboardingCare.imageset/onboarding-care.png` | Produced + validated |
| App icon — default | iOS application icon | Generated square raster | `LaundryPets/Assets.xcassets/AppIcon.appiconset/AppIcon-Default.png` | Produced + validated at 1024 px and 40 px |
| App icon — dark | Dark appearance icon | Generated square raster derived from approved icon | `LaundryPets/Assets.xcassets/AppIcon.appiconset/AppIcon-Dark.png` | Produced + validated at 1024 px and 40 px |
| App icon — tinted | Tinted appearance icon with mask-friendly values | Generated square raster derived from approved icon | `LaundryPets/Assets.xcassets/AppIcon.appiconset/AppIcon-Tinted.png` | Produced + validated after targeted color correction and neutral grayscale normalization |

Core UI text, controls, stage route, weather symbols, care-state colors, dividers, and animation remain semantic SwiftUI/SF Symbols and are not rasterized.

Generation prompts, source plates, visual contact sheets, pixel checks, hashes, and asset-catalog compilation evidence are recorded in `.impeccable/assets/PRODUCTION_EVIDENCE.md`.
