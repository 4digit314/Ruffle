# M8 host concept directions

**17 December correction:** M8/#43 and host #45 are reopened after the owner
rejected the installed procedural host likeness and animation quality. Earlier
art acceptance/closeout below is historical. A larger, reference-derived
[three-style animated review sample](Fidelity-review-v2/README.md) is available; it is not yet
accepted or integrated into production. Other delivered packs remain recorded.
The [new anatomy/likeness pose study](Fidelity-review-v3/README.md) uses the owner-selected
Option 04 master likeness across all three styles and increases host height to 75%.
Final motion and production integration remain open.


**Acceptance update, 16 December:** the owner approved the [implemented rig](Rig-review-v1/README.md) likeness/style and winter artwork and requested final delivery and closure of #44/#45. See the [acceptance record](../../../../docs/m8-delivery-acceptance.md). The historical concept handoff below remains the brief; concept selection and later implemented-art approval are distinct recorded decisions.

Owner decision, 16 December 2026: **retain Options 01, 02 and 04 for animation; retain Option 03 as a backup for static content.** The sheets below are local concept/source references. They are not yet runtime assets, extracted puppet parts, completed rigs or accepted animation clips. No source photographs are included in this checkout.

| Sheet | Direction | Owner-assigned role |
| --- | --- | --- |
| [Option 01](host-option-01.png) | Detailed ink and watercolour | Retain for animated content |
| [Option 02](host-option-02.png) | Pen-and-ink caricature | Retain for animated content |
| [Option 04](host-option-04.png) | Soft pencil and wash | Retain for animated content |
| [Option 03](host-option-03-static-backup.png) | Cut-paper puppet | Static-content backup only |

All four were generated with the built-in imagegen tool in generate-with-subject-references mode. The owner's privately supplied MR1/MR2/MR3 photographs provided likeness references only; the tuxedo/bow tie/pocket square/shoes and gift/greeting/walking poses follow the owner's brief. The original photograph backgrounds, sponsors, cigar and microphone were excluded. These generated originals are concept artwork, not photographs or event-imported media. The initial service call failed; the successful retry produced Option 01, followed by three separately prompted alternatives at the owner's request. Tool/model internals and deterministic regeneration are not claimed.

Generation briefs: Option 01 requested a refined ink/pencil/watercolour editorial cut-paper sheet with natural adult proportions, four tuxedo poses and a face inset. Option 02 requested a more graphic nib-and-hatching caricature, stronger brows and lightly exaggerated head/nose. Option 03 requested simplified geometric paper layers, an economical face, paper grain and separable limb silhouettes. Option 04 requested fine graphite/coloured-pencil contours, gentle washes, natural proportions and soft sketch edges. All requested the same recognisable silver-haired/glasses host, complete hands/shoes, an ivory/pale paper ground, consistent likeness, black tuxedo and no copied TV artwork. Prompts are recorded in the creation-session tool calls.

## Historical production handoff

Use one shared joint/action vocabulary with three independently authored visual skins for Options 01/02/04. Each skin needs separate head, hair, glasses, torso/lapels/shirt/bow tie/pocket square, upper/lower arms, hands, upper/lower legs, shoes and gift, with consistent pivots and front/three-quarter/profile views. A full pose-sheet crop is insufficient for articulation: hidden surfaces and joint overlaps must be drawn explicitly. Preserve the differences between the three directions rather than flattening every style into the cut-paper look.

Flutter can cache and composite authored textured parts alongside vector detail, preserving ink/wash/pencil texture; Android Compose Canvas remains the bounded snow/effects layer. Avoid repainting a complete detailed raster every frame or introducing per-frame platform-channel artwork. Load the selected skin, not all style atlases at once. Measure decoded texture memory and transitions when real production parts exist; these concept PNG byte counts are not an app asset budget or measured rig performance.

Develop idle/wave/gift/walk first, then handshake/doorway/vehicle actions. Review silhouette, face consistency, joints, hand anatomy and small-screen legibility in motion before bundling. Option 03 remains outside the animated-skin list unless the owner later changes its assigned role. The app's current procedural host remains a placeholder until the production parts and their animation are integrated and validated. Preserve these versioned concept files rather than overwriting them during iteration.
