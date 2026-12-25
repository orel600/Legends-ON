# Measurement report: rune_stamp

What Claude can check without ears. Your ears decide the rest.

- Loudness: -16.19 LUFS, range 0.0 LU, true peak -2.64 dBTP
- File boundary: -200.0 dBFS; mono loss: -0.33 dB; DC offset: 0.000221; whole-file crest: 17.42 dB.
- DC and crest are diagnostic only; silence affects whole-file crest. These checks do not detect all clicks, masking, hiss or harshness.

## Checks: 6/6 pass

| Check | Result | Detail |
|---|---|---|
| signal present | pass | peak -2.7 dBFS |
| quiet file boundaries | pass | edge -200.0 dBFS; limit -54 dBFS, inspect trim/fades if failed |
| mono retention | pass | mono power loss -0.33 dB; limit -6 dB, inspect phase/width if failed |
| loudness | pass | -16.19 LUFS (target -16) |
| true peak | pass | -2.64 dBTP (max -1.0) |
| sub is mono | pass | correlation 1.0 |
| hit lands: stamp @ 0.02s | n/a | too close to the start or end to measure |

## Cheapness checks: 0 warning(s) in 8 judged

Signs that a sound reads as cheap or generated. A warning is something to fix or to explain; a pass is not a verdict on how it sounds.

| Check | Result | Detail |
|---|---|---|
| hits do not climb a scale | pass | no run of repeated hits moves by 3/4/5/7/12 semitones |
| no bare synth tone | pass | no layer is made of clean sine partials (3 layers measured) |
| no water-drop pings | pass | no layer is a stream of short clean pings |
| debris is heavy, not toys | n/a | no debris, rubble or fragment layer in the stems |
| recordings are full resolution | pass | 3 recorded layer(s), none cut off sharply below 14 kHz |
| the hit's attack is sharp | pass | 0.02 s: 7.06 ms |
| repeats differ | pass | 2 events, 2 variations, no two alike |
| held tones move | n/a | no sustained pitched layer in the stems |
| recordings keep their highs | pass | 0 of 3 recorded layers are low-passed from their first moment |
| weight is recorded, not a sine | pass | no sine layer carries the body |
| the mids clear between events | n/a | not judged under 4 s |
