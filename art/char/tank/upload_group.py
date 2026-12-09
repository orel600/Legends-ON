# Upload files to the LegendsOn group (1009357979) through Open Cloud with the group key.
# fbx -> Model, png -> Image, ogg/mp3 -> Audio. Prints one JSON line per file: {file, assetId}. Never prints the key.
# Usage: python upload_group.py <out.json> <file> [<file> ...]
import json
import mimetypes
import os
import sys
import time
import urllib.request
import uuid
import winreg

GROUP = 1009357979
KIND = {'.fbx': ('Model', 'model/fbx'), '.png': ('Image', 'image/png'), '.ogg': ('Audio', 'audio/ogg'),
        '.mp3': ('Audio', 'audio/mpeg'), '.rbxmx': ('Animation', 'model/x-rbxm')}


def key():
    v = os.environ.get('ROBLOX_GROUP_API_KEY')
    if v:
        return v
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, 'Environment') as k:
        return winreg.QueryValueEx(k, 'ROBLOX_GROUP_API_KEY')[0]


def call(req):
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return json.loads(r.read() or b'{}')
    except urllib.error.HTTPError as e:
        raise SystemExit(f'HTTP {e.code}: {e.read()[:400]!r}')


def upload(path, k):
    ext = os.path.splitext(path)[1].lower()
    atype, ctype = KIND[ext]
    name = os.path.splitext(os.path.basename(path))[0][:50]
    meta = {'assetType': atype, 'displayName': name, 'description': 'Legends ON Tank overhaul',
            'creationContext': {'creator': {'groupId': str(GROUP)}}}
    b = uuid.uuid4().hex
    body = (f'--{b}\r\nContent-Disposition: form-data; name="request"\r\nContent-Type: application/json\r\n\r\n'
            f'{json.dumps(meta)}\r\n--{b}\r\nContent-Disposition: form-data; name="fileContent"; '
            f'filename="{os.path.basename(path)}"\r\nContent-Type: {ctype}\r\n\r\n').encode() + open(path, 'rb').read() \
        + f'\r\n--{b}--\r\n'.encode()
    req = urllib.request.Request('https://apis.roblox.com/assets/v1/assets', data=body, method='POST',
                                 headers={'x-api-key': k, 'Content-Type': f'multipart/form-data; boundary={b}'})
    op = call(req)
    opid = op.get('path', '').split('/')[-1] or op.get('operationId')
    for _ in range(60):
        if op.get('done'):
            break
        time.sleep(2)
        op = call(urllib.request.Request(f'https://apis.roblox.com/assets/v1/operations/{opid}',
                                         headers={'x-api-key': k}))
    resp = op.get('response', {})
    return {'file': os.path.basename(path), 'type': atype, 'assetId': resp.get('assetId'),
            'moderation': resp.get('moderationResult', {}).get('moderationState'), 'done': op.get('done')}


if __name__ == '__main__':
    k = key(); res = []
    for p in sys.argv[2:]:
        r = upload(p, k); res.append(r); print(json.dumps(r))
    json.dump(res, open(sys.argv[1], 'w'), indent=1)
