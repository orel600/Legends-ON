# Measurement report: invert_snap

What Claude can check without ears. Your ears decide the rest.

- Loudness: -15.92 LUFS, range 0.0 LU, true peak -1.23 dBTP
- File boundary: -200.0 dBFS; mono loss: 0.0 dB; DC offset: 0.000213; whole-file crest: 19.19 dB.
- DC and crest are diagnostic only; silence affects whole-file crest. These checks do not detect all clicks, masking, hiss or harshness.

## Checks: 6/6 pass

| Check | Result | Detail |
|---|---|---|
| signal present | pass | peak -1.39 dBFS |
| quiet file boundaries | pass | edge -200.0 dBFS; limit -54 dBFS, inspect trim/fades if failed |
| mono retention | pass | mono power loss 0.0 dB; limit -6 dB, inspect phase/width if failed |
| loudness | pass | -15.92 LUFS (target -16) |
| true peak | pass | -1.23 dBTP (max -1.0) |
| sub is mono | pass | correlation 1.0 |
| hit lands: snap @ 0.01s | n/a | too close to the start or end to measure |

## Cheapness checks: 1 warning(s) in 8 judged

Signs that a sound reads as cheap or generated. A warning is something to fix or to explain; a pass is not a verdict on how it sounds.

| Check | Result | Detail |
|---|---|---|
| hits do not climb a scale | pass | no run of repeated hits moves by 3/4/5/7/12 semitones |
| no bare synth tone | pass | no layer is made of clean sine partials (2 layers measured) |
| no water-drop pings | pass | no layer is a stream of short clean pings |
| debris is heavy, not toys | n/a | no debris, rubble or fragment layer in the stems |
| recordings are full resolution | pass | 1 recorded layer(s), none cut off sharply below 14 kHz |
| the hit's attack is sharp | pass | 0.01 s: 1.6 ms |
| repeats differ | **WARN** | 1 of 2 variations match the main take above 0.995 (identical repeats read as a machine: vary pitch, level, start point or source per hit) |
| held tones move | n/a | no sustained pitched layer in the stems |
| recordings keep their highs | pass | 0 of 1 recorded layers are low-passed from their first moment |
| weight is recorded, not a sine | pass | no sine layer carries the body |
| the mids clear between events | n/a | not judged under 4 s |
