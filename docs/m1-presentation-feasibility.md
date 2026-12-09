# M1 Android presentation feasibility — work in progress

Issue [#5](https://github.com/4digit314/Ruffle/issues/5) remains in progress. This is an isolated probe, not the production presentation controller or the WP09 restoration saga.

## Preliminary tablet observations

On 9 December 2026 an unshrunk release APK with isolated application ID was built from uncommitted working-tree changes and installed on a Galaxy Tab S10+ running Android 16, build `BP4A.251205.006.X826BXXSBDZI2`. The APK SHA-256 was `68b39ac971e940ce7505920b1de96b4268b4ca2a3751bcc54347259013dd4898`. These observations do not establish acceptance for a later revision.

| Capability | Preliminary observation | Still required |
| --- | --- | --- |
| Brightness | Probe reported window override 0.75 after entry and -1 after Stop and background. Global brightness read 77 before and after the background check. The operator confirmed the brightness check passed. | Check preservation across other settings and termination independently. |
| Immersive UI | The operator confirmed hiding and showing system bars worked. | Recheck the final revision and interruption paths. |
| Sound | The operator confirmed the test tone was audible. | Recheck the final revision, focus, interruption and cleanup. |
| DND | Initial access absent and filter 1. After temporary grant, Android reported an active probe-owned priority rule and filter 2. Stop reported rule removal, no pending cleanup and filter 1. A subsequent force-stop and relaunch reported owned rule removal, no pending cleanup and filter 1. Access was revoked afterward; inspection showed access absent and filter 1. | Denial result, manual path, existing rules, background, revoked-access recovery and other crash windows need explicit tests. |
| Rotation/windowing | The operator confirmed rotation worked. Initial inspection reported landscape and no multi-window. | Exercise split-screen and recreation. |
| Stop / background / abnormal termination | Probe has best-effort cleanup; no universal termination guarantee. | Complete lifecycle matrix and failure/recovery testing. |

The isolated APK is debug-signed and is not a pilot build. The temporary DND grant was returned to its initial absent state. No iOS result is implied; Mac/Xcode and physical iPad remain unavailable.

## Revised candidate

The revised isolated unshrunk APK SHA-256 is `3fb618bd972475eb515dc29940ba4f374e1ba8f8703f242ff02977af45f3bba0`. On the same tablet, absent DND access produced `DND_DENIED` and a manual-preparation option. Entry reported a 0.75 window override; Stop returned it to -1. With temporary access, the probe reported a supported app-owned rule and filter 2; Stop, background, and force-stop/relaunch each reported the rule removed, no pending cleanup and filter 1. When access was revoked while the rule was active, the filter remained 2 and the probe reported cleanup pending; after access was granted again, Stop removed the rule and the filter returned to 1. Access was then revoked, and inspection confirmed it was absent, with filter 1 and no cleanup pending. The operator confirmed brightness, an audible sound-check tone, system-bar hiding and showing, rotation, DeX split-screen and Stop worked on this candidate; the probe reported multi-window true. Forced termination can prevent cleanup until relaunch; power loss remains untested on device. Revoked access can leave DND active until the user grants access again and cleanup is retried.
