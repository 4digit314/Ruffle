# Ruffle: GitHub publication and verification record

| Item | Result |
|---|---|
| Authorisation | User approved implementation plan on 9 December 2026 |
| Personal owner | `4digit314`, verified through GitHub account APIs |
| Public repository | [4digit314/Ruffle](https://github.com/4digit314/Ruffle) |
| Personal project | [Ruffle-Project, project 6](https://github.com/users/4digit314/projects/6) |
| Project visibility | Private, preserving the personal-project default; source repository is public as requested |
| Milestones | 7, using the requested `RUFLE-Mx` spelling |
| Work items | 26 open issues, using stable `RUFFLE-XY-Mn-mm` IDs |
| Dependency relationships | 50 native GitHub blocked-by relationships |
| Initial workflow | WP01 Ready; 25 remaining items Backlog; no application work marked implemented |
| Acceptance target | Samsung Galaxy Tab S10+, local Android test APK; physical iPad parity retained |

## Milestones

| Milestone | Scope | Issues |
|---|---|---:|
| [RUFLE-M1](https://github.com/4digit314/Ruffle/milestone/1) | Feasibility and platform validation | 5 |
| [RUFLE-M2](https://github.com/4digit314/Ruffle/milestone/2) | Secure application foundation | 4 |
| [RUFLE-M3](https://github.com/4digit314/Ruffle/milestone/3) | Events and guest registration | 3 |
| [RUFLE-M4](https://github.com/4digit314/Ruffle/milestone/4) | Durable raffle and recovery | 3 |
| [RUFLE-M5](https://github.com/4digit314/Ruffle/milestone/5) | Media and full-screen presentation | 5 |
| [RUFLE-M6](https://github.com/4digit314/Ruffle/milestone/6) | Android local pilot | 3 |
| [RUFLE-M7](https://github.com/4digit314/Ruffle/milestone/7) | iOS parity and v1 handover | 3 |

The [milestone project plan](Ruffle-Milestone-Project-Plan-v1.0.md) and [machine-readable manifest](Ruffle-Project-Plan-v1.0.json) map every approved package to its stable business ID. GitHub issue numbers currently correspond to package numbers 1–26; future business IDs must remain stable regardless of issue numbering.

## Project configuration

The repository is linked to the project. Custom fields: Priority, Module, Phase, Effort, Estimate min (days), Estimate max (days), Work ID, Dependencies and Blocked reason. Native fields include Status, Labels, Milestone and Repository. Workflow options: Backlog, Ready, In progress, Blocked, In review and Done.

Configured views:

- [Delivery board](https://github.com/users/4digit314/projects/6/views/2): board layout, displaying work ID, priority, module, phase, milestone, effort and dependency metadata.
- [Prioritised work](https://github.com/users/4digit314/projects/6/views/3): table exposing the planning fields and estimates; priority is recorded as a field, not a claim that an API sort rule was applied.
- [Android pilot](https://github.com/users/4digit314/projects/6/views/4): excludes iOS-specific work and the final iOS-parity/handover phase.
- [iOS track](https://github.com/users/4digit314/projects/6/views/5): includes iOS-specific work and the final iOS-parity/handover phase.

The auto-generated View 1 remains available. Optional board grouping and table sorting were not configured: the available GraphQL view input exposes visible fields/filter/layout, while the documented REST view-creation route returned 404 for this personal project. The browser was not signed in, so no UI change was attempted behind an authentication boundary. All issue/project metadata and native dependency relationships are configured independently of these display preferences. A signed-in project owner can choose Status columns and priority sorting in the GitHub UI.

Labels cover module (including secondary module tags), phase, priority P0/P1/P2, effort S/M/L, work type and platform. Each issue contains its approved deliverable, scoped acceptance criteria, dependencies, estimate, design links and completion-evidence expectations. No due dates or assignees were invented.

## Verification completed

Read the published state back from GitHub and compared it with the approved manifest:

- All 26 issue IDs/titles mapped to the correct repository milestone.
- Every expected label and project membership was present.
- Every priority/module/phase/effort/estimate/work-ID/dependency/status field matched the manifest.
- All 50 native blocked-by edges matched the approved predecessor list, with no extra edges.
- The repository link and all four named project views were present.
- The initial status was Ready for WP01 and Backlog for every dependent work item.

Published the research, technical design, implementation plan, milestone plan and provisioning scripts on `main`. The workspace is connected to the repository as `origin`. Local API payloads/state are ignored in `.project-setup/`; no authentication token or signing key is included in the project plan.

## Next implementation entry point

[RUFFLE-RE-M1-01 / issue #1](https://github.com/4digit314/Ruffle/issues/1) establishes the toolchains and actual Galaxy Tab S10+ baseline. Application code and feasibility experiments have not been implemented by publishing this plan. Android pilot acceptance and cross-platform v1 completion remain separate gates.
