"""Upload files to the LegendsOn group via Open Cloud (group key from HKCU env ROBLOX_GROUP_API_KEY, never printed).
usage: upload_group.py OUT.json FILE[:Type] ...   Type: Image (png), Model (fbx). Prints name -> assetId."""
import json, mimetypes, os, sys, time, uuid, urllib.request, winreg
GROUP = 1009357979
def key():
    k = os.environ.get("ROBLOX_GROUP_API_KEY")
    if k: return k
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as h:
        return winreg.QueryValueEx(h, "ROBLOX_GROUP_API_KEY")[0]
KEY = key()
def req(url, data=None, headers=None, method=None):
    r = urllib.request.Request(url, data=data, headers={"x-api-key": KEY, **(headers or {})}, method=method)
    with urllib.request.urlopen(r, timeout=120) as resp:
        return json.loads(resp.read())
def upload(path, atype):
    name = os.path.splitext(os.path.basename(path))[0]
    meta = {"assetType": atype, "displayName": name, "description": "Legends ON Fire Mage Meteor V4",
            "creationContext": {"creator": {"groupId": GROUP}}}
    b = uuid.uuid4().hex; ct = {"png": "image/png", "fbx": "model/fbx"}[path.rsplit(".", 1)[1].lower()]
    body = (f"--{b}\r\nContent-Disposition: form-data; name=\"request\"\r\nContent-Type: application/json\r\n\r\n{json.dumps(meta)}\r\n"
            f"--{b}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{os.path.basename(path)}\"\r\nContent-Type: {ct}\r\n\r\n").encode()
    body += open(path, "rb").read() + f"\r\n--{b}--\r\n".encode()
    op = req("https://apis.roblox.com/assets/v1/assets", body, {"Content-Type": f"multipart/form-data; boundary={b}"}, "POST")
    for _ in range(60):
        if op.get("done"):
            return op["response"]["assetId"]
        time.sleep(2)
        op = req("https://apis.roblox.com/assets/v1/" + op["path"])
    raise RuntimeError("timeout " + path)
out = sys.argv[1]; res = json.load(open(out)) if os.path.exists(out) else {}
for spec in sys.argv[2:]:
    path, _, atype = spec.partition(":")
    atype = atype or ("Model" if path.lower().endswith(".fbx") else "Image")
    aid = upload(path, atype); res[os.path.basename(path)] = int(aid); print(os.path.basename(path), aid)
    json.dump(res, open(out, "w"), indent=1)
