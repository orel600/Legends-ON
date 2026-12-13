"""Install the Eclipse Descent hero harness into the open MeteorV4Game TEST COPY (Edit). Ours; no Legends ON code changes.
  ReplicatedStorage.EclipseDescentKit: the scratch skill copy's UNMODIFIED Fx, Elements, Sprites, Eclipse, Mesh, MeshData(+parts),
      SpriteDataLibInk(+parts), SpriteDataLibInkdescent(+parts), a stub SpriteData (the kit's fire data is not needed)
  ReplicatedStorage.EclipseDescent (Enabled=true) + EclipseDescentLayer
  StarterPlayerScripts.EclipseDescentHero (cue "E")
The V4 launch comes from the place's own ReplicatedStorage.MeteorV4 (unchanged).
    STUDIO_NAME=MeteorV4Game python install_hero.py SKILL_COPY_DIR [--driver-only]"""
import glob, os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SK = sys.argv[1]
LU = os.path.join(SK, "scripts", "luau")
CH = 120000


def lit(t):
    eq = "=" * 4
    while f"]{eq}]" in t:
        eq += "="
    return f"[{eq}[{t}]{eq}]"


def run(code):
    with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8", newline="\n") as f:
        f.write(code)
    for _ in range(3):
        r = subprocess.run(["node", os.path.join(SK, "scripts", "studio.mjs"), "luau", f.name, "Edit"], capture_output=True, text=True)
        if r.returncode == 0:
            break
    os.unlink(f.name)
    print((r.stdout or r.stderr).strip()[-200:])
    if r.returncode:
        raise SystemExit("failed")


if "--driver-only" not in sys.argv:
    run("local RS=game:GetService('ReplicatedStorage') local o=RS:FindFirstChild('EclipseDescentKit') if o then o:Destroy() end "
        "local f=Instance.new('Folder') f.Name='EclipseDescentKit' f:SetAttribute('Color', Color3.fromRGB(255,110,34)) f:SetAttribute('Kit','Eclipse') f.Parent=RS "
        "if not RS:FindFirstChild('CrimsonKit') then local c=Instance.new('Folder') c.Name='CrimsonKit' c.Parent=RS end return 'folder'")
    names = ["Fx", "Elements", "Sprites", "Eclipse", "Mesh", "MeshData"] + sorted(
        os.path.basename(p)[:-5] for p in glob.glob(os.path.join(LU, "MeshData[0-9]*.luau"))) + sorted(
        os.path.basename(p)[:-5] for p in glob.glob(os.path.join(LU, "SpriteDataLib*.luau"))
        if os.path.basename(p).startswith(("SpriteDataLibInk", "SpriteDataLibInkdescent")))
    srcs = {m: open(os.path.join(LU, m + ".luau"), encoding="utf-8").read() for m in names}
    srcs["SpriteData"] = "-- stub: this harness ships only the ink library and the descent art\nreturn {}\n"
    for m, s in srcs.items():
        parts = [s[i:i + CH] for i in range(0, len(s), CH)]
        for k, p in enumerate(parts):
            if k == 0:
                run(f"local f=game.ReplicatedStorage.EclipseDescentKit local m=Instance.new('ModuleScript') m.Name='{m}' m.Source={lit(p)} m.Parent=f return '{m} 1/{len(parts)}'")
            else:
                run(f"local m=game.ReplicatedStorage.EclipseDescentKit['{m}'] m.Source=m.Source..{lit(p)} return '{m} {k+1}/{len(parts)} '..#m.Source")

mod = open(os.path.join(HERE, "EclipseDescentLayer.luau"), encoding="utf-8").read()
drv = open(os.path.join(HERE, "EclipseDescentHero.client.luau"), encoding="utf-8").read()
run("local RS=game:GetService('ReplicatedStorage') local f=RS:FindFirstChild('EclipseDescent') "
    "if not f then f=Instance.new('Folder') f.Name='EclipseDescent' f.Parent=RS end f:SetAttribute('Enabled',true) f:SetAttribute('Only','') "
    "local o=f:FindFirstChild('EclipseDescentLayer') if o then o:Destroy() end "
    f"local m=Instance.new('ModuleScript') m.Name='EclipseDescentLayer' m.Source={lit(mod)} m.Parent=f "
    "local S=game:GetService('StarterPlayer').StarterPlayerScripts local d=S:FindFirstChild('EclipseDescentHero') if d then d:Destroy() end "
    f"d=Instance.new('LocalScript') d.Name='EclipseDescentHero' d.Source={lit(drv)} d.Parent=S "
    "return ('layer %d, hero driver %d'):format(#m.Source,#d.Source)")
