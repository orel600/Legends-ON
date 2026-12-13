"""Install the test adapter into the open place (Edit), after `build.py --kit eclipse --film`:
ReplicatedStorage.EclipseAdapt.EclipseImpactAdapter (ModuleScript) and StarterPlayerScripts.EclipseAdaptTest (LocalScript).
Touches nothing the kit built. Uses the skill copy's studio.mjs (STUDIO_NAME picks the Studio).
    STUDIO_NAME=Place2 python install_adapter.py SKILL_COPY_DIR [--screen on|off]
--screen off sets the kit's own ScreenFxNearby attribute to false (the kit's native switch for its screen layer:
no world dim, no ink frames, no shake, no FOV, sky sun kept), for both A and B."""
import os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SK = sys.argv[1]
screen = "on"
if "--screen" in sys.argv:
    screen = sys.argv[sys.argv.index("--screen") + 1]


def lit(t):
    eq = "=" * 2
    while f"]{eq}]" in t:
        eq += "="
    return f"[{eq}[{t}]{eq}]"


def run(code):
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8", newline="\n") as f:
        f.write(code)
    try:
        r = subprocess.run(["node", os.path.join(SK, "scripts", "studio.mjs"), "luau", f.name, "Edit"], capture_output=True, text=True)
    finally:
        os.unlink(f.name)
    print((r.stdout or r.stderr).strip()[-300:])
    if r.returncode:
        raise SystemExit(r.returncode)


mod = open(os.path.join(HERE, "EclipseImpactAdapter.luau"), encoding="utf-8").read()
drv = open(os.path.join(HERE, "EclipseAdaptTest.client.luau"), encoding="utf-8").read()
run(
    "local RS=game:GetService('ReplicatedStorage') local o=RS:FindFirstChild('EclipseAdapt') if o then o:Destroy() end "
    "local f=Instance.new('Folder') f.Name='EclipseAdapt' f.Parent=RS "
    f"local m=Instance.new('ModuleScript') m.Name='EclipseImpactAdapter' m.Source={lit(mod)} m.Parent=f "
    "local S=game:GetService('StarterPlayer').StarterPlayerScripts local d=S:FindFirstChild('EclipseAdaptTest') if d then d:Destroy() end "
    f"d=Instance.new('LocalScript') d.Name='EclipseAdaptTest' d.Source={lit(drv)} d.Parent=S "
    f"RS.CrimsonKit:SetAttribute('ScreenFxNearby', {'true' if screen == 'on' else 'false'}) "
    "return ('installed: adapter %d chars, driver %d chars, kit=%s ScreenFxNearby=%s'):format(#m.Source, #d.Source, "
    "tostring(RS.CrimsonKit:GetAttribute('Kit')), tostring(RS.CrimsonKit:GetAttribute('ScreenFxNearby')))"
)
