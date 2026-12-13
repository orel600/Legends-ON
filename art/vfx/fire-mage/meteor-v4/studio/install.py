"""Install the MeteorV4 test harness into the open Studio place (Edit; test place only):
ReplicatedStorage.MeteorV4 (module), StarterPlayer.StarterPlayerScripts.MeteorV4Test (LocalScript), ReplicatedStorage.CrimsonKit
(the film cue folder). With --hot, pushes the module into the running Play client instead (Client datamodel).
    STUDIO_NAME=MeteorV4Game python install.py [--hot]"""
import os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
STUDIO = r"C:\Users\orel6\.claude\skills\vfx-designer\scripts\studio.mjs"


def lit(text):
    eq = "=" * 4
    while f"]{eq}]" in text:
        eq += "="
    return f"[{eq}[{text}]{eq}]"


mod = open(os.path.join(HERE, "MeteorV4.luau"), encoding="utf-8").read()
drv = open(os.path.join(HERE, "MeteorV4Test.client.luau"), encoding="utf-8").read()
if "--hot" in sys.argv:
    code = (
        "local RS = game:GetService('ReplicatedStorage')\n"
        "local old = RS:FindFirstChild('MeteorV4')\n"
        f"local m = Instance.new('ModuleScript') m.Name = 'MeteorV4' m.Source = {lit(mod)}\n"
        "if old then old.Name = 'MeteorV4_old' end m.Parent = RS if old then old:Destroy() end\n"
        "local ps = game.Players.LocalPlayer.PlayerScripts\n"
        "local od = ps:FindFirstChild('MeteorV4Test') if od then od.Disabled = true od:Destroy() end\n"
        f"local d = Instance.new('LocalScript') d.Name = 'MeteorV4Test' d.Source = {lit(drv)} d.Parent = ps\n"
        "return 'hot module ' .. #m.Source .. ' driver ' .. #d.Source\n"
    )
    target = "Client"
else:
    code = (
        "local RS = game:GetService('ReplicatedStorage')\n"
        "local SPS = game:GetService('StarterPlayer').StarterPlayerScripts\n"
        "local function put(parent, cls, name, src)\n"
        "  local old = parent:FindFirstChild(name) if old then old:Destroy() end\n"
        "  local s = Instance.new(cls) s.Name = name s.Source = src s.Parent = parent return #src end\n"
        f"local a = put(RS, 'ModuleScript', 'MeteorV4', {lit(mod)})\n"
        f"local b = put(SPS, 'LocalScript', 'MeteorV4Test', {lit(drv)})\n"
        "if not RS:FindFirstChild('CrimsonKit') then local f = Instance.new('Folder') f.Name = 'CrimsonKit' f.Parent = RS end\n"
        "return 'installed module ' .. a .. ' driver ' .. b\n"
    )
    target = "Edit"
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8", newline="\n") as f:
    f.write(code)
r = subprocess.run(["node", STUDIO, "luau", f.name, target], capture_output=True, text=True)
print((r.stdout or r.stderr).strip()[-400:])
os.unlink(f.name)
