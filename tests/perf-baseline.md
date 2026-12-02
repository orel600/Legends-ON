# Perf baseline: unify-1202

QUINN, 2.12.2026. Measured on `fix/unify-1202` @07ff537 (be41bd6 adds only schema defaults), in Orel's dev place "Legends ON". One player (Studio Play), with the Device Simulator set to **iPhone 17 Pro** (874x402; viewport 750x381). Script: `tests/studio/unify-1202/perf-sample.client.luau`.

**Limits.** This is a Studio PC run:
- Studio caps rendering at 60 fps, so the client frame times below are a floor, not phone numbers.
- Studio memory (`Stats:GetTotalMemoryUsageMb`) is the whole Studio process, not the game.
- Real phone FPS and memory come from `tests/manual/iphone-checklist.md`.

## Load

| What | Value |
|---|---|
| Server: script start → town built | 0.05 s (5,773 instances) |
| Server: → world zones built | 0.07 s (1,944 instances) |
| Server: → Validator + model inventory | 0.17 s |
| Player join → "data loaded (DataStore)" | about 1.0 s |
| Client: process start → measured (title screen up) | about 15 s (includes Studio client boot) |
| World census ([WorldPerf]) | 10,829 parts, 727 cast shadow, 78 lights, 23 emitters |
| Workspace instances on the client | 14,761 in town; 15,145 in the arena with 28 creatures |

## Frame time and network (client, 10 s samples)

| Scene | Avg ms | p95 ms | Max ms | Remotes in /s | Send kbps |
|---|---|---|---|---|---|
| Title screen over town | 16.67 | 18.10 | 19.36 | 0 | 0.8 |
| Town, HUD up, idle | 16.67 | 18.14 | 19.65 | 0 | 0.7 |
| **Busiest:** Stage 1 arena with 28 creatures (20 W1 + 8 W3), god mode | 16.67 | 18.49 | 20.43 | 9.2 (CombatEvent 9.1, StageEvent 0.1) | 2.2 |

## Server (busiest scene, 5 s)

| What | Value |
|---|---|
| Heartbeat interval avg / p95 / max | 16.66 / 18.14 / 19.28 ms |
| `Stats.HeartbeatTimeMs` median / max | 0.31 / 0.67 ms |
| Physics step | 1.41 ms |
| Awake parts | 84 |

## Memory

| Side | Value | Note |
|---|---|---|
| Server | 3,541 MB | whole Studio process: not usable as a game number |
| Client | 3,536 → 3,559 MB (town → busy arena, +23 MB) | same caveat; only the delta means something |

**Reading:** server work is light (under 1 ms of a 16.7 ms frame with 28 creatures). The client numbers are capped by Studio. The real phone question is the 10.8k-part world with 727 shadow casters and 78 lights: measure it on the iPhone (checklist).
