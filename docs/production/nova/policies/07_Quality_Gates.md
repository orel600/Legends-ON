# Quality Gates
**V3.1 policy.** Each row requires a version, evidence and reviewer. Use PASS, FAIL, WARN, NOT TESTED, or N/A with a reason. An untested device remains open. When Orel's decision is needed, record PENDING, ACCEPTED or REJECTED with the specific message and artifact.

| Gate | Evidence | Release condition |
|---|---|---|
| Scope and identity | Work order, approved vs protected elements, comparison reference | Scope is attributable. New balance/mechanic work has a matching hero/attack grant. |
| Native Skill Preflight | The work order's list of original skill files consulted, native workflow, functions/assets/examples, principles, validation and justified deviations, with Inspected/Planned/Executed/Reused/Verified/Failed/N/A labels | Complete before any implementation starts. A work order without it is not ready. A missing original source is a disclosed blocker. |
| Skill execution | Version, native step/command name, run log and generated output | Document what ran on this version and what was reused. A loaded skill, file, installed tool, QA script run or one imported bundled texture alone cannot pass this row; native authoring means the skill's own workflow produced the hero elements. |
| Motion and model | Contact and craft QA, skin/grip, timing, collisions, triangle/texture delta and warnings | Correct data and observable pose/contact at game scale. Inspect warnings in the affected frame. |
| Picture and readability | Native picture/motion report, reference and previous take, matched game capture, identical exposure, facing, FOV, distance, scene, resolution and timing | Primary silhouette, target and first contact readable; art reviewer gives a comparative decision. Preserve failed metric and its context. A daylight exception requires a recorded rationale and an independent game-view decision. |
| Integration and mobile | Camera hand-back, HUD, server hit alignment, touch view and worst expected overlap. Measure frame time/FPS on the stated device when claiming performance. | Device simulator supports framing. Frame count of a 60 fps capture alone cannot establish device performance. Mark two-player checks separately. |
| Audio | Visual decision, approved estimate, actual take/charge, source licence and synchronized audition | Visual approval precedes paid audio. Phone playback preserves the intended cue. Renew approval for a paid retry. |
| Owner disposition | Exact version and owner message where personal acceptance is needed | Expansion occurs only on the accepted scope. An art recommendation, group moderation or “delivered” label has its own status. |

**Worked example.** Meteor b05: model PASS, motion PASS, picture FAIL (near-black 19%, coverage 68%), art REJECTED. Phone performance NOT TESTED in the cited evidence; SFX deferred. Hold scale-up and paid audio. Preserve lighting, fixture and version for an authorized future comparison.

### Artistic acceptance (2026-12-13 update)
A material failure of silhouette, flame quality, depth, composition, impact or reference fidelity blocks acceptance even when every beat exists and every technical gate passes. Independent art review is separate from technical QA and is never replaced by it. QA thresholds are never moved to turn a FAIL into a PASS; a native gate exception is documented explicitly with its reason. Compare real video frames at matching times and angles. Fix recording defects (dropped frames, duplicate frames) before measuring motion. A PASS WITH NOTES is kept as history and does not override a later owner rejection (Meteor V4: art review PASS WITH NOTES, owner REJECTED 2026-12-13).

### Final acceptance
Independent art PASS is required for substantial work; technical PASS never substitutes. Owner visual approval precedes new attack audio. Record all six disciplines for a hero rebuild and mark deferred work incomplete. Preserve the normal gameplay view, mobile framing and native labelled layer breakdown. No real-device performance claim from emulation.
