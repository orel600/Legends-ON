# Measurement report: shield_hum

What Claude can check without ears. Your ears decide the rest.

- Loudness: -18.05 LUFS, range 0.23 LU, true peak -8.31 dBTP
- File boundary: -19.79 dBFS; mono loss: -0.66 dB; DC offset: 5.4e-05; whole-file crest: 14.34 dB.
- DC and crest are diagnostic only; silence affects whole-file crest. These checks do not detect all clicks, masking, hiss or harshness.

## Checks: 5/6 pass

| Check | Result | Detail |
|---|---|---|
| signal present | pass | peak -8.32 dBFS |
| quiet file boundaries | **FAIL** | edge -19.79 dBFS; limit -54 dBFS, inspect trim/fades if failed |
| mono retention | pass | mono power loss -0.66 dB; limit -6 dB, inspect phase/width if failed |
| loudness | pass | -18.05 LUFS (target -18) |
| true peak | pass | -8.31 dBTP (max -1.0) |
| sub is mono | pass | correlation 1.0 |

## Cheapness checks: 0 warning(s) in 7 judged

Signs that a sound reads as cheap or generated. A warning is something to fix or to explain; a pass is not a verdict on how it sounds.

| Check | Result | Detail |
|---|---|---|
| hits do not climb a scale | pass | no run of repeated hits moves by 3/4/5/7/12 semitones |
| no bare synth tone | pass | no layer is made of clean sine partials (3 layers measured) |
| no water-drop pings | pass | no layer is a stream of short clean pings |
| debris is heavy, not toys | n/a | no debris, rubble or fragment layer in the stems |
| recordings are full resolution | pass | 3 recorded layer(s), none cut off sharply below 14 kHz |
| the hit's attack is sharp | n/a | no marked hit with highs to measure (mark hits in the recipe's beats) |
| repeats differ | pass | 3 events, 2 variations, no two alike |
| held tones move | n/a | no sustained pitched layer in the stems |
| recordings keep their highs | pass | 0 of 3 recorded layers are low-passed from their first moment |
| weight is recorded, not a sine | pass | no sine layer carries the body |
| the mids clear between events | n/a | not judged under 4 s |
