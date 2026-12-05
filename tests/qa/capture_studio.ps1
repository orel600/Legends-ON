# QA capture for Legends ON (QUINN). Records the Roblox Studio window with ffmpeg gdigrab.
# Sharpness audit (bob3/sharpness-audit.md, item 5): full view, 60 fps, CRF 16-18, no half-width side-by-sides.
#
# Before recording (by hand, once per Studio session):
#   1. Studio > File > Studio Settings > Rendering: Editor Quality Level = Level 21 (max), Graphics Mode = Direct3D11,
#      and Anti-aliasing / MSAA on. (Scripts can't set these: RobloxScript capability.)
#   2. Make the 3D viewport as large as the monitor allows: View > Full Screen (or close the side panels),
#      so the crop below is close to 1920x1080 on a 1920x1080 monitor.
#   3. Hide the HUD / townsfolk with the QA snippet (ScreenGuis moved to ReplicatedStorage.QA_GuiHold).
#
# Usage:
#   .\capture_studio.ps1 -Out C:\path\take.mp4 -Seconds 20                # crop = auto (viewport offsets below)
#   .\capture_studio.ps1 -Out take.mp4 -Seconds 10 -Crop "1566:750:6:186" # explicit crop w:h:x:y
#   .\capture_studio.ps1 -Out take.mp4 -Seconds 10 -Scale1080            # pad/scale the crop to 1920x1080
#
# Side-by-sides: stack the two views vertically (vstack) at full width, or hstack to 3840x1080,
# so each view keeps its full resolution. Audio comes from the Studio MCP video_capture (game audio),
# aligned with a YAVG motion-onset cross-correlation (see tests/qa/README.md).
param(
  [Parameter(Mandatory=$true)][string]$Out,
  [double]$Seconds = 20,
  [string]$Window = "Legends ON - Roblox Studio",
  [string]$Crop = "1566:750:6:186",
  [int]$Crf = 17,
  [switch]$Scale1080
)
$ff = (Get-Command ffmpeg -ErrorAction Stop).Source
$vf = "crop=$Crop"
if ($Scale1080) { $vf += ",scale=1920:1080:force_original_aspect_ratio=decrease:flags=lanczos,pad=1920:1080:(ow-iw)/2:(oh-ih)/2" }
# Record losslessly fast, then the caller re-encodes the cut at CRF 16-18 (x264 preset slow).
$args = @('-y','-f','gdigrab','-framerate','60','-t',"$Seconds",'-i',"`"title=$Window`"",'-vf',$vf,
          '-c:v','libx264','-preset','ultrafast','-crf','0','-pix_fmt','yuv444p',"`"$Out.raw.mkv`"")
Start-Process -FilePath $ff -ArgumentList $args -WindowStyle Hidden -Wait
& $ff -v error -y -i "$Out.raw.mkv" -c:v libx264 -preset slow -crf $Crf -pix_fmt yuv420p -movflags +faststart "$Out"
Remove-Item "$Out.raw.mkv" -ErrorAction SilentlyContinue
Write-Output "wrote $Out (CRF $Crf, crop $Crop)"
