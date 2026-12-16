---

---

# M8 content implementation plan

Current scope update, 16 December 2026: the owner deferred all iOS work indefinitely, with no provisioning planned. See the [deferral record](../../docs/ios-deferral.md) and [non-iOS closeout](../../docs/m8-closeout.md). The approved historical plan below is retained; physical iPad #56 remains open in the deferred RUFLE-M7 iOS Backlog and is not an active delivery commitment. M8 is closed after completion of its non-iOS scope. M6 remains separate.

16 December implementation update: the original winter foundation has been extended with the working articulated host, skippable six-second intro and three-second acknowledgement celebration while completing #44/#45. [Rig review](../Art/M8/Host/Rig-review-v1/README.md) and [memory investigation #57](https://github.com/4digit314/Ruffle/issues/57) record the owner-approved implemented artwork and the completed passing 30-minute hybrid memory screen; [delivery acceptance](../../docs/m8-delivery-acceptance.md) records the explicit finalization instruction for #44/#45. The original delivery sequencing below is retained as the approved baseline; it does not mark those gates passed or move work into M6.

15 December 2026. Parent: [RUFFLE-ME-M8-01, #43](https://github.com/4digit314/Ruffle/issues/43). Milestone: [RUFLE-M8](https://github.com/4digit314/Ruffle/milestone/8). This is separate from M6. The owner has authorised starting winter; the owner has approved the wider catalogue and work-item breakdown below for board publication. No M6 acceptance claim or delivery date is added.

## First delivery: winter

Ship an original procedural winter theme through the existing bundled catalogue and media surface. Flutter draws the landscape, sketch outlines, cabin and a replaceable tuxedo host; Android Compose Canvas draws a bounded snow layer. Flutter draws that layer on iOS, other platforms, reduced-motion presentation and native-adapter failure. Both renderers have distinct responsibilities, rather than duplicate complete scenes. Keep the existing imported/encrypted media path.

Begin with three immutable, versioned ambient presets: snowy evening, blue hour and quiet night. Give each a stable asset key, palette, independent visual seed, particle count and a bounded repeating motion period. Generate particles once; calculate their current position from elapsed time. Do not retain frame history, produce a multi-hour video, or use draw-selection randomness. Preserve preset keys in event snapshots. Never replace existing home assignments; use winter only when home has no assignment. Existing events keep their chosen backgrounds.

The first implementation is an ambient foundation with a procedural static frame. Owner likeness, polished short sequences, exported video and final art approval follow separately. The owner supplied MR1.jpg, MR2.jpg and MR3.jpg during this session. Use swept-back grey hair, glasses and formalwear as visual references, with MR2 guiding the tuxedo/bow tie. Keep the photos private and create original character art; photo backgrounds, sponsors and other incidental details are not part of the brief. The provisional illustrated host still needs owner likeness approval before final character production.

## Shared creative direction

Use original ink/pencil contours, restrained coloured washes, paper-like backgrounds, articulated cut-out characters and layered camera movement. Reduce contour jitter to a small, slow displacement; reserve rapid transformations for optional short intros. The named television opening is a reference for multiplane/cut-out movement, not a source of copied graphics, music, logo, characters or shot sequence. The [Ravensbourne archive](https://www.ravensbourne.ac.uk/bbc-motion-graphics-archive/have-i-got-news-you-2003) describes that animation vocabulary; final Ruffle scenes have their own festive narrative.

The linking host wears black tuxedo, black bow tie and dress shoes, a pocket square and an optional elegant hat. Establish a reusable rig: idle, walk, wave, handshake, give/receive gift, enter/exit doorway and enter/exit vehicle. Anchor the character in the visible part of every scene. Other people wear locally grounded attire appropriate to the activity; cultural dress belongs to its particular community/event. Include animals and bicycles, cars, trains or planes where the storyboard supports them.

Owner direction on 16 December: retain host concepts 01, 02 and 04 as animation directions; keep 03 as a backup for static content. See the [local concept/source handoff](../Art/M8/Host/README.md). Develop shared actions with distinct visual skins; the generated pose sheets are not finished articulated assets.

Fill the opening content viewport edge to edge, behind foreground controls. Use cover scaling plus responsive foreground anchors, rather than letterboxing. Backgrounds may extend under system insets; controls respect safe areas. Reserve a low-detail central region and test actual home cards, wheel, counter and winner contrast. Validate landscape, portrait, split screen and large text. A landmark montage is explicitly a collage, not a claim that distant landmarks share one skyline.

## Deliverables per approved sub-theme

| Deliverable | Proposed length / behaviour | Acceptance |
| --- | --- | --- |
| Ambient | 20–60 second movement cycles, indefinitely reused | Stable memory; gentle variations at safe cycle boundaries; seamless motion |
| Intro | 6–10 seconds, skippable | Host arrives or greets; settles into ambient; never blocks Start/Spin |
| Celebration | 2–4 seconds | Gift/light/ribbon motif; no baked ticket number; committed winner remains Flutter text |
| Poster | Procedural still and catalogue thumbnail | Recognisable landmark/host; stable reduced-motion and failure state |
| Optional MP4 | Finite silent clip from approved storyboard | Offline native playback; reproducible source/export; explicit byte budget |

These are proposed production ranges, not additional completed content. Ambient, intro, celebration and poster share palette, rig and source geometry. Audio is optional, separately licensed/original and governed by app sound settings; musical visual references do not require shipping a recording.

## Theme catalogue proposal

Each semicolon-separated sub-theme below gets its own content set above. Each family also gets a mixed travel/cultural montage. The owner approved this scope and creation of the wider board backlog; final artwork is reviewed per pack.

| Family | Individual sub-themes | Mixed scene / host activity |
| --- | --- | --- |
| Generic Christmas | Decorated tree and gift table; Santa and reindeer journey; festive lit village | Host delivers gifts, greets Santa, waves as sleigh passes; winter remains a separately selectable non-Christmas preset |
| London / Britain | Westminster/Elizabeth Tower (Big Ben); St Paul's; Tower Bridge; English stately-house/rail journey; Edinburgh/Scottish celebration; Welsh castle/harp celebration | Host travels by train/car between original postcards, greets guests; Scottish and Welsh traditions retain their identities |
| Tallinn / Estonia | Old Town/Raekoja plats; Niguliste; Tallinn TV Tower; Saaremaa island/windmill/coast; Kihnu island community; Setomaa/Seto celebration; Song and Dance Celebration atmosphere | Host walks the square, delivers a gift, boards a ferry and greets performers; distinct Kihnu/Seto attire references |
| Copenhagen / Denmark | Nyhavn canal; Round Tower; Amalienborg arrival; Danish coast/lighthouse; town cycling; midsummer/community celebration | Host cycles or arrives by canal boat and greets guests at a lit square |
| France | Eiffel Tower; Louvre courtyard; Arc de Triomphe; Loire château; Provence market/lavender; vineyard/harvest; regional festival/food table | Host arrives at a château, greets musicians and offers a gift basket; wine is an optional table motif |
| Germany | Berlin/Brandenburg Gate; Munich/Marienplatz; Stuttgart/Schlossplatz; Cologne/cathedral and Rhine; Bonn/cultural promenade; Bamberg/river town hall; regional festival/food-and-beer garden | Host travels by train between postcards, greets guests and presents gifts; regional attire/music is scene-specific |

Reference research supports London [landmarks](https://www.visitlondon.com/things-to-do/sightseeing/famous-landmarks-london), [Scottish dress](https://www.visitscotland.com/things-to-do/culture-history/kilts-tartan), [Welsh cultural festivals](https://www.visitwales.com/info/introduction-wales), [Estonian heritage](https://visitestonia.com/en/what-to-do/unesco-heritage-in-estonia), [Niguliste](https://nigulistemuuseum.ekm.ee/en/getting-here/), Copenhagen [Nyhavn](https://www.visitcopenhagen.com/copenhagen/planning/nyhavn-gdk474735), [Round Tower](https://www.visitcopenhagen.com/copenhagen/areas/neighborhoods/what-to-see-and-do-in-the-city-centre), [cycling](https://www.visitcopenhagen.com/copenhagen/things-to-do/biking/bike-bridges), French [food and wine](https://www.france.fr/fr/liste-theme/gastronomie-vin/) and German [cities/attractions](https://www.germany.travel/en/top-100/travel-attractions.html). These are factual/visual research references, not licences to bundle website imagery. Landmark/costume/music references and artwork provenance receive per-pack review before release.

## Cross-genre overlap

Technically feasible: combine one location scene graph with a compatible festivity overlay, shared host rig and palette. Christmas is the supplied festivity genre; start with Christmas × London, Tallinn, Copenhagen, France and Germany. For example, Raekoja plats gets a tree and gift handoff, Nyhavn gets reflected strings of light, and London gets a festive river journey. One overlay can be reused across multiple individually approved location sub-themes.

Define overlay compatibility (ground/sky/doorway anchors, lighting palette, snow allowance, host activity and safe region). Use one particle budget across base and overlay. Snow/lights must not obscure landmarks or controls. Keep the host present once. Transition only outside winner reveal, with deterministic seeds and independent visual RNG. Winter is a weather layer, not a substitute for Christmas iconography. Defer arbitrary location × location combinations to a postcard montage so geography remains clear. Do not generate the full Cartesian product: approve a small representative set first and expand from validated templates.

## Hybrid implementation and lifecycle

Use current Flutter catalogue keys and immutable event media assignments. Introduce a versioned preset/rig definition without a database migration for the first pack. Future richer metadata includes renderer roles, source revisions, crop anchors, durations, bytes and provenance. Android's bounded native view receives preset and running state, not per-frame channel traffic or business data. Dispose composition/channel on view disposal. Stop animation on background/inactive/hidden route, Pause, reduced motion and disabled tickers. Freeze theme transitions during reveal. Native adapter failure leaves Flutter scenery and switches to Flutter effects. Limit full-screen platform views to one.

Flutter [platform-view documentation](https://docs.flutter.dev/platform-integration/android/platform-views) identifies composition trade-offs; [Compose graphics](https://developer.android.com/develop/ui/compose/graphics/draw/overview) supports the Canvas effect layer. Reuse the lab's API-36-compatible pins initially, rather than upgrading SDK scope for M8. Regenerate dependency locks when integrating Compose. iOS uses Flutter drawing; physical iPad evidence remains open. Remotion is optional offline export for elaborate authored clips, not required for winter ambient and not a runtime dependency.

## Work items and dependencies

The owner approved these work items for publication; the published issue links are recorded below. #43 remains the parent and preserves the historical comparison evidence with its binding-method correction. Its fully-live integration figures are not a production renderer ranking; normal-binding three-renderer revalidation remains tracked under #55.

| Work ID | Scope / output | Dependencies |
| --- | --- | --- |
| RUFFLE-ME-M8-02 | Winter foundation: presets, Flutter scene, Compose snow, fallback, full viewport, lifecycle | #43; explicitly authorised now |
| RUFFLE-UX-M8-03 | Owner likeness and reusable tuxedo character rig; approve turnaround and actions | MR1/MR2/MR3 received; concept directions 01/02/04 retained for animation, 03 static backup; implemented rig/actions and winter artwork owner-approved on 16 December |
| RUFFLE-ME-M8-04 | Original moving-sketch language, timeline/overlay contract and preview contact sheets | Winter foundation, rig |
| RUFFLE-ME-M8-05 | Christmas individual sets and montage | Contract, rig |
| RUFFLE-ME-M8-06 | London / British individual sets and montage | Contract, rig |
| RUFFLE-ME-M8-07 | Tallinn / Estonian individual sets and montage | Contract, rig |
| RUFFLE-ME-M8-08 | Copenhagen / Danish individual sets and montage | Contract, rig |
| RUFFLE-ME-M8-09 | French individual sets and montage | Contract, rig |
| RUFFLE-ME-M8-10 | German individual sets and montage | Contract, rig |
| RUFFLE-ME-M8-11 | Five representative location × Christmas compositions | Christmas + respective location |
| RUFFLE-ME-M8-12 | Bundle approved catalogue, presets, thumbnails, short clips and source/licence manifests offline | Approved content sets; separate packaging item |
| RUFFLE-QA-M8-13 | Validate APK size, offline/home/event selection, snapshots and locked references, failure/recovery, safe areas and accessibility | Packaging |
| RUFFLE-PL-M8-14 | Physical iPad renderer/fallback and lifecycle parity | Packaging, iPad availability |

Every content issue includes each listed sub-theme, a family montage, ambient/intro/celebration/poster outputs, host/transport actions, sources, package cost and review evidence. Split into per-sub-theme children if a family exceeds a reviewable batch. Packaging is separately tracked from artwork completion. Do not mark the parent Done from winter alone.

## Batches and ownership for later parallel production

1. Foundation batch now: winter end-to-end implementation and approved plan. Finish the shared art/character contract before independent pack production.
2. Shared batch: one owner for theme schema/rig; another may research references and storyboards. Freeze version 1 contract and character approval before independent production.
3. Production batch A: Christmas, Britain and Estonia in parallel, each owning only its theme directory and reference manifest.
4. Production batch B: Denmark, France and Germany in parallel using the same frozen contract. Each family reviewed as small sub-theme sets.
5. Combination batch: Christmas overlay owner and location owners create one approved overlap each; central integration owner alone edits catalogue/shared contracts.
6. Release batch: central bundling, Galaxy profiling and independent iPad validation. Integrate approved packs incrementally; reserve media/storage budgets per batch.

This schedules parallel tasks without starting agents or content jobs now. A contract change is coordinated by its owner; contributors do not overwrite each other's changes.

## Verification and release gates

Winter first: test deterministic presets, bounded particle count, full cover at tablet aspect ratios, pause/reduced-motion/background behaviour, native failure fallback and catalogue selection. Run Flutter analysis/relevant regression tests and an Android build with locked dependencies. Compare Compose and Flutter visually on Galaxy; repeat 30-minute 60 Hz profiling for the actual hybrid scene with complete direct thermal sampling and real overlays. Keep functional integration checks separate from ambient probes using the normal production binding and real timers. Earlier #43 numbers describe three separate renderers under a forced-rendering live-test policy, not normal production playback or this new hybrid. Do not copy those results as hybrid measurements.

Per pack: approve storyboard/contact sheet and owner likeness; inspect loop seam, character continuity, safe areas, excessive flashing and audio settings; verify offline after fresh installation, interruptions/rotation/lock and event snapshot retention. Provisional budgets: <=160 snow particles, 30 effect updates/s, no growing history, <=5 MiB compressed artwork per procedural pack and explicit separate MP4 byte accounting. Benchmark against a matching normal-binding baseline; sustained memory growth or regression triggers optimisation and another measurement before acceptance. Agree total library/APK byte ceiling after first real pack build; no unmeasured runtime or temperature promise.

Keep raw device logs and portraits out of the public repository. Commit only original approved artwork/code, sanitised aggregate evidence and redistribution manifests. The owner approved this plan and creation of the wider backlog in this session. Production proceeds through the dependencies and art-review gates; the first winter/host batch is owner-approved for delivery; the remaining theme/library gates stay open.


## Published work items

- [RUFFLE-ME-M8-02](https://github.com/4digit314/Ruffle/issues/44) — Build the first bundled winter theme with Flutter and Compose Canvas
- [RUFFLE-UX-M8-03](https://github.com/4digit314/Ruffle/issues/45) — Create and approve the owner tuxedo character rig
- [RUFFLE-ME-M8-04](https://github.com/4digit314/Ruffle/issues/46) — Define reusable moving-sketch timelines and theme overlay contracts
- [RUFFLE-ME-M8-05](https://github.com/4digit314/Ruffle/issues/47) — Create Christmas sub-theme content and festive montage
- [RUFFLE-ME-M8-06](https://github.com/4digit314/Ruffle/issues/48) — Create London and British sub-themes and travel montage
- [RUFFLE-ME-M8-07](https://github.com/4digit314/Ruffle/issues/49) — Create Tallinn and Estonian sub-themes and travel montage
- [RUFFLE-ME-M8-08](https://github.com/4digit314/Ruffle/issues/50) — Create Copenhagen and Danish sub-themes and travel montage
- [RUFFLE-ME-M8-09](https://github.com/4digit314/Ruffle/issues/51) — Create French sub-themes and travel montage
- [RUFFLE-ME-M8-10](https://github.com/4digit314/Ruffle/issues/52) — Create German sub-themes and travel montage
- [RUFFLE-ME-M8-11](https://github.com/4digit314/Ruffle/issues/53) — Compose Christmas with five location themes
- [RUFFLE-ME-M8-12](https://github.com/4digit314/Ruffle/issues/54) — Bundle approved theme content in the offline built-in app library
- [RUFFLE-QA-M8-13](https://github.com/4digit314/Ruffle/issues/55) — Validate M8 content on Galaxy with sustained hybrid measurements
- [RUFFLE-PL-M8-14](https://github.com/4digit314/Ruffle/issues/56) — Validate M8 Flutter content fallback and lifecycle on physical iPad
