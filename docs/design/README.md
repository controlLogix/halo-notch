# Halo design system · Ribbon 2.1

![Ribbon design guide](guide.png)

Run `build/Halo.app/Contents/MacOS/Halo --design` after `scripts/bundle.sh`. The guide uses the same SwiftUI controls as the app. Select an accent, switch the card between resting and selected, try a disabled button, then reset. Close the window to exit. This mode starts before any clipboard, capture, provider or network services.

## Identity

![Eclipse, Ribbon, Orbit and Horizon studies](identity-studies.png)

**Ribbon** is the primary identity. Two rounded stems and a rising fold form the H in Halo. Use the full glass tile for app surfaces and the flat silhouette for small monochrome placements. Eclipse, Orbit and Horizon remain in the original study for reference.

| Use | Source | Treatment |
| --- | --- | --- |
| macOS app and Settings | [Transparent master](../../Resources/Brand/Ribbon.png) | Use the complete tile with its existing padding. Run `scripts/icon.zsh` to create the ten 1× and 2× representations in `build/Halo.icns`. |
| Menu bar | [HaloMark](../../Sources/Halo/src/components/atoms/HaloMark/HaloMark.swift) | 18 pt template. macOS controls the color. Keep the accessible name “Halo”. |
| In-app identity | HaloMark with HaloDesign.spectrum | Use once at 48–68 pt in an empty state. Keep action icons semantically specific. |
| Print and web | [Vector logo](../../Resources/Brand/Halo.svg) | Inline with currentColor. Set the foreground explicitly on dark backgrounds. |
| Name | Halo | System rounded bold, title case. Keep half a cap height between symbol and name. |

The mark uses a 24-unit square with 7.5-unit stems and round ends. The band rises from lower left to upper right. Keep the two gaps that separate the folds open, even at menu size. Leave a quarter of the mark width clear around standalone placements. Update the SVG and Swift path together.

## Foundations

[HaloDesign.swift](../../Sources/Halo/src/components/atoms/HaloDesign/HaloDesign.swift) defines shared values. Use the semantic name in product code. The samples below describe the intent of each role.

| Role | Value | Use |
| --- | --- | --- |
| Spectrum | Blue → periwinkle → violet | Brand mark on ink |
| Today | Cornflower blue | Agenda, media, notes and status |
| Clipboard / Shelf | Sky / apricot | Copied material / saved files |
| Ask / Actions / Extensions | System mint / system pink / lavender | AI / commands / integrations |
| Ink / opaqueInk | Midnight glass backing / solid near-black | Panel with standard / increased contrast or reduced transparency |
| Title / control | 22 bold rounded / 12 medium | Headings / button labels |
| Control insets / panel gap | 10 horizontal, 6 vertical / 14 pt | Capsule padding / header separation |
| Card / panel | 13 / 38 pt | Continuous corners / lower notch corners |
| Selection / press | 140 ms ease-out / spring response 0.25, damping 0.7 | Selection fade / 96% pressed scale |

## Component choices

- Use **NotchPanelTemplate** for the open panel. Protect the hardware cutout and keep its backing black.
- Use **haloCard** for rows and tiles. Pair a selected tint with a checkmark or another visible cue and the selected accessibility trait.
- Use **haloGlass** for secondary controls and **haloGlassProminent** for the primary action. Respect Reduce Motion on presses. The compatibility layer provides material on older systems.
- Use **HeaderIconButton** for labeled, icon-only tools and **KeyCap** for key hints. Keep destructive actions and permission disclosures explicit.
- Prefer system text styles for reading. Allow selection or scrolling for long content. Reserve the spectrum for branding so tab colors retain their meaning.

## Change record

| Version | App | Decision | Review evidence |
| --- | --- | --- | --- |
| 2.1 · 2026-12-13 | 0.5.0 | Added the Today accent and a two-column layout. Compact Mac rails reserve the center for the camera. | [Today](../screenshots/today.png) · [Desktop](../screenshots/desktop-today.png) |
| 2.0 · 2026-12-12 | 0.3.2 | Adopted study 02, Ribbon, as the preferred Halo identity. Changed the mark and spectrum while preserving all five tab accents. | [Guide](guide.png) · [Ask](../screenshots/ask.png) · [Settings](../screenshots/editor.png) |
| 1.0 · 2026-12-12 | 0.3.1 | Selected Eclipse, established tokens and interactive guide. Existing tab colors retained for continuity. | [Eclipse guide](https://github.com/controlLogix/halo-notch/blob/d3131a5/docs/design/guide.png) · [Original master](../../Resources/Brand/Eclipse.png) |

For each visual change, add a row with the version, surface, decision, reason and before/after references. Use a minor version for additions and a major version when existing roles change meaning. Update the guide specimen and shared definitions together. Keep earlier decisions in this table and use Git history for previous captures.

Before release, run `swift test`, rebuild the signed bundle and inspect the guide and affected demo screens. Check the smallest and largest representations, both menu bar appearances, keyboard navigation, VoiceOver labels, reduced motion, reduced transparency and increased contrast. Record any missing coverage. Only use sample data in committed screenshots.
