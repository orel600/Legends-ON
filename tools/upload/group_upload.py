"""Upload art files to the LegendsOn group (1009357979) with the group Open Cloud key (env ROBLOX_GROUP_API_KEY).

fbx -> Model, png -> Image, rbxmx/rbxm (a KeyframeSequence) -> Animation. Prints and writes {file: asset id}. Never prints the key.
Usage: python tools/upload/group_upload.py out.json file1 [file2 ...]
"""

import json
import mimetypes
import os
import sys
import time
import urllib.request
import uuid

GROUP = 1009357979
API = "https://apis.roblox.com/assets/v1/"
KEY = os.environ.get("ROBLOX_GROUP_API_KEY")
if not KEY:
    try:
        import winreg

        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
            KEY = winreg.QueryValueEx(k, "ROBLOX_GROUP_API_KEY")[0]
    except OSError:
        KEY = None
if not KEY:
    sys.exit("ROBLOX_GROUP_API_KEY not set")

TYPES = {
    ".fbx": ("Model", "model/fbx"),
    ".png": ("Image", "image/png"),
    ".rbxmx": ("Animation", "model/x-rbxm"),
    ".rbxm": ("Animation", "model/x-rbxm"),
}


def call(req):
    req.add_header("x-api-key", KEY)
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read())


def upload(path):
    ext = os.path.splitext(path)[1].lower()
    atype, mime = TYPES[ext]
    name = os.path.splitext(os.path.basename(path))[0]
    meta = {
        "assetType": atype,
        "displayName": name[:50],
        "description": os.environ.get("UPLOAD_DESCRIPTION", "Legends ON Warrior Stormforged"),
        "creationContext": {"creator": {"groupId": str(GROUP)}},
    }
    b = uuid.uuid4().hex
    with open(path, "rb") as f:
        data = f.read()
    body = (
        f'--{b}\r\nContent-Disposition: form-data; name="request"\r\nContent-Type: application/json\r\n\r\n'.encode()
        + json.dumps(meta).encode()
        + f'\r\n--{b}\r\nContent-Disposition: form-data; name="fileContent"; filename="{os.path.basename(path)}"\r\nContent-Type: {mime}\r\n\r\n'.encode()
        + data
        + f"\r\n--{b}--\r\n".encode()
    )
    req = urllib.request.Request(API + "assets", data=body, method="POST")
    req.add_header("Content-Type", f"multipart/form-data; boundary={b}")
    op = call(req)
    opid = op.get("operationId") or op.get("path", "").split("/")[-1]
    for _ in range(60):
        if op.get("done"):
            break
        time.sleep(2)
        op = call(urllib.request.Request(API + "operations/" + opid))
    resp = op.get("response") or {}
    return resp.get("assetId"), resp.get("moderationResult", {}).get("moderationState")


def main():
    out = sys.argv[1]
    res = json.load(open(out)) if os.path.exists(out) else {}
    for p in sys.argv[2:]:
        key = os.path.basename(p)
        if res.get(key, {}).get("id"):
            print(key, "already", res[key]["id"])
            continue
        try:
            aid, mod = upload(p)
        except Exception as e:  # report and go on
            aid, mod = None, f"error {e}"
        res[key] = {"id": aid, "moderation": mod}
        print(key, aid, mod)
        json.dump(res, open(out, "w"), indent=1)


if __name__ == "__main__":
    main()
