# Tank FX preview (TN1-TN8, styles A/B/C)

Source of the page claude.ai/artifact/JinabaTi5S9ZDCqdU2Ngpp. `fx.js` holds every effect as canvas code; `shell.html` is the page around it.
Build the page: replace `/*FX*/` in shell.html with fx.js, after replacing `const EL={}/*EL_SLOT*/;` with the base64 of `art/audio/tank/*.mp3` keyed by file name.
Approved options get ported 1:1 into flipbooks rendered from this same code (the WN1 method).
