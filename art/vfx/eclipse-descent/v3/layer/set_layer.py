"""Toggle the Eclipse Descent layer in the running Play client (ours). The layer is client-side; A and B differ only
by this attribute, nothing else is rebuilt between them.
    STUDIO_NAME=Place2 python set_layer.py SKILL_COPY_DIR on|off [ONLY]      ONLY = "" | sky | pillar | bolts | collapse
    STUDIO_NAME=Place2 python set_layer.py SKILL_COPY_DIR read              prints Ground / HitAt / Perf"""
import os, subprocess, sys, tempfile

SK, mode = sys.argv[1], sys.argv[2]
only = sys.argv[3] if len(sys.argv) > 3 else ""
if mode == "read":
    code = ("local f=game.ReplicatedStorage.EclipseDescent return ('Ground=%s HitAt=%s LastEnabled=%s AliveAtHit035=%s AliveAtHit060=%s Perf=%s')"
            ":format(tostring(f:GetAttribute('Ground')),tostring(f:GetAttribute('HitAt')),tostring(f:GetAttribute('LastEnabled')),tostring(f:GetAttribute('AliveAtHit035')),tostring(f:GetAttribute('AliveAtHit060')),tostring(f:GetAttribute('Perf')))")
else:
    code = (f"local f=game.ReplicatedStorage.EclipseDescent f:SetAttribute('Enabled',{'true' if mode == 'on' else 'false'}) "
            f"f:SetAttribute('Only','{only}') return 'Enabled='..tostring(f:GetAttribute('Enabled'))..' Only='..f:GetAttribute('Only')")
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False, encoding="utf-8", newline="\n") as f:
    f.write(code)
r = subprocess.run(["node", os.path.join(SK, "scripts", "studio.mjs"), "luau", f.name, "Client"], capture_output=True, text=True)
os.unlink(f.name)
print((r.stdout or r.stderr).strip()[-600:])
sys.exit(r.returncode)
