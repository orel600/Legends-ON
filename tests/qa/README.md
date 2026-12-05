# QA capture tools (QUINN)
- `capture_studio.ps1`: records the Studio window (gdigrab, 60 fps), re-encodes at CRF 16-18. See the header for the one-time Studio settings (max render quality, MSAA, full-screen viewport).
- Side-by-sides: vstack (full width each view) or hstack to 3840 px wide; never scale a view down to 640-960 px.
- Game audio: Studio MCP `video_capture` (30 s limit per clip); align it to the gdigrab take with a tblend/signalstats YAVG cross-correlation, then mux.
- Mark the logged key-press time in each video (drawtext) and measure lateness from the press, not from video alignment.
