"""Install the Eclipse Descent layer into the open Studio place (Edit), after `build.py --kit eclipse --film`.
Ours (not part of the vfx-designer package). Adds, and touches nothing the kit built:
  ReplicatedStorage.CrimsonKit.SpriteDataLibInkdescent(+1..N)   bundled library art imported by the skill's own
                                                             `scripts/sprites.py descent OUT --library ... --luau`
  ReplicatedStorage.EclipseDescent (Folder, attrs Enabled=false, Only="")
  ReplicatedStorage.EclipseDescent.EclipseDescentLayer       the layer (ModuleScript)
  StarterPlayer.StarterPlayerScripts.EclipseDescentDriver    the cue listener (LocalScript)
    STUDIO_NAME=Place2 python install_layer.py SKILL_COPY_DIR [--driver-only]
Remove it again: python install_layer.py SKILL_COPY_DIR --remove"""
import glob, os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SK = sys.argv[1]


def lit(t):
    eq = "=" * 2
    while f"]{eq}]" in t:
        eq += "="
    return f"[{eq}[{t}]{eq}]"


def run(code, dm="Edit"):
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8", newline="\n") as f:
        f.write(code)
    try:
        for _ in range(3):
            r = subprocess.run(["node", os.path.join(SK, "scripts", "studio.mjs"), "luau", f.name, dm], capture_output=True, text=True)
            if r.returncode == 0:
                break
    finally:
        os.unlink(f.name)
    print((r.stdout or r.stderr).strip()[-300:])
    if r.returncode:
        raise SystemExit(r.returncode)


if "--remove" in sys.argv:
    run("local RS=game:GetService('ReplicatedStorage') local n=0 "
        "for _,m in RS.CrimsonKit:GetChildren() do if string.match(m.Name,'^SpriteDataLibInkdescent') then m:Destroy() n+=1 end end "
        "local f=RS:FindFirstChild('EclipseDescent') if f then f:Destroy() n+=1 end "
        "local d=game:GetService('StarterPlayer').StarterPlayerScripts:FindFirstChild('EclipseDescentDriver') if d then d:Destroy() n+=1 end "
        "return 'removed '..n")
    sys.exit(0)

if "--driver-only" not in sys.argv:
    for path in sorted(glob.glob(os.path.join(SK, "scripts", "luau", "SpriteDataLibInkdescent*.luau"))):
        name = os.path.basename(path)[:-5]
        src = open(path, encoding="utf-8").read()
        run("local K=game:GetService('ReplicatedStorage').CrimsonKit "
            f"local o=K:FindFirstChild('{name}') if o then o:Destroy() end "
            f"local m=Instance.new('ModuleScript') m.Name='{name}' m.Source={lit(src)} m.Parent=K "
            f"return '{name} '..#m.Source")

mod = open(os.path.join(HERE, "EclipseDescentLayer.luau"), encoding="utf-8").read()
drv = open(os.path.join(HERE, "EclipseDescentDriver.client.luau"), encoding="utf-8").read()
run(
    "local RS=game:GetService('ReplicatedStorage') local f=RS:FindFirstChild('EclipseDescent') "
    "if not f then f=Instance.new('Folder') f.Name='EclipseDescent' f:SetAttribute('Enabled',false) f:SetAttribute('Only','') f.Parent=RS end "
    "local o=f:FindFirstChild('EclipseDescentLayer') if o then o:Destroy() end "
    f"local m=Instance.new('ModuleScript') m.Name='EclipseDescentLayer' m.Source={lit(mod)} m.Parent=f "
    "local S=game:GetService('StarterPlayer').StarterPlayerScripts local d=S:FindFirstChild('EclipseDescentDriver') if d then d:Destroy() end "
    f"d=Instance.new('LocalScript') d.Name='EclipseDescentDriver' d.Source={lit(drv)} d.Parent=S "
    "return ('layer %d chars, driver %d chars, Enabled=%s'):format(#m.Source,#d.Source,tostring(f:GetAttribute('Enabled')))"
)
