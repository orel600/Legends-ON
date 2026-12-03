#!/usr/bin/env python3
"""Small Roblox Open Cloud client for GitHub Actions (Legends ON).

The API key comes ONLY from the ROBLOX_API_KEY environment variable (a GitHub Actions secret).
It is never printed. Uses only the Python standard library.

Commands:
  download <place_id> <out.rbxl> [version]        current (or a given) place file (to keep Studio-only models)
  save <universe_id> <place_id> <file.rbxl>       saves a version (versionType=Saved, players see nothing)
  publish <universe_id> <place_id> <file.rbxl>    PUBLISHES to players; refuses unless ALLOW_PUBLISH=yes
  smoke <universe_id> <place_id> <version|latest> [--main-code]  runs tests/cloud/smoke.luau in Roblox's cloud
      (--main-code: the place has main's code, not this PR's; a service new in the PR only warns)
"""

import gzip
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request

BASE = "https://apis.roblox.com"

SCOPE_HINTS = {
    "download": "the key needs read access to the place asset (Assets: read, and Legacy Assets if Roblox asks for it)",
    "save": "the key needs Universe Places: write for this experience",
    "publish": "the publish key needs Universe Places: write for this experience",
    "smoke": "the key needs Luau Execution: read and write for this experience",
}


def fail(message):
    print(f"::error::{message}")
    sys.exit(1)


def key():
    value = os.environ.get("ROBLOX_API_KEY", "")
    if not value:
        fail("ROBLOX_API_KEY secret is not set in the repository (Settings > Secrets and variables > Actions)")
    return value


def request(method, url, body=None, content_type=None, step="", auth=True, retries=4, retry_404=False):
    headers = {"User-Agent": "legends-on-ci"}
    if auth:
        headers["x-api-key"] = key()
    if content_type:
        headers["Content-Type"] = content_type
    for attempt in range(retries + 1):
        req = urllib.request.Request(url, data=body, method=method, headers=headers)
        try:
            with urllib.request.urlopen(req, timeout=300) as resp:
                return resp.read()
        except urllib.error.HTTPError as err:
            text = err.read().decode("utf-8", "replace")[:600]
            retryable = (429, 500, 502, 503, 504) + ((404,) if retry_404 else ())
            if err.code in retryable and attempt < retries:
                wait = 10 * (attempt + 1)
                print(f"HTTP {err.code}, retrying in {wait}s")
                time.sleep(wait)
                continue
            hint = f" Hint: {SCOPE_HINTS.get(step, '')}." if err.code in (401, 403) else ""
            fail(f"{step}: HTTP {err.code} from {url.split('?')[0]}: {text}{hint}")
        except (urllib.error.URLError, TimeoutError, OSError) as err:
            if attempt < retries:
                time.sleep(10)
                continue
            fail(f"{step}: network error: {err}")
    fail(f"{step}: gave up")


def download(place_id, out, version="latest"):
    url = f"{BASE}/asset-delivery-api/v1/assetId/{place_id}"
    if version != "latest":
        if not version.isdigit():
            fail("download: version must be a number or 'latest'")
        url += f"/version/{version}"
    meta = json.loads(request("GET", url, step="download"))
    location = meta.get("location")
    if not location:
        fail(f"download: no location in response (keys: {list(meta)})")
    data = request("GET", location, step="download", auth=False)
    if data[:2] == b"\x1f\x8b":
        data = gzip.decompress(data)
    if not data.startswith(b"<roblox!"):
        fail("download: the file is not a binary Roblox place; stopping so nothing gets overwritten")
    with open(out, "wb") as handle:
        handle.write(data)
    print(f"downloaded the current place: {len(data)} bytes")


def upload(universe_id, place_id, path, version_type, step):
    with open(path, "rb") as handle:
        data = handle.read()
    url = f"{BASE}/universes/v1/{universe_id}/places/{place_id}/versions?versionType={version_type}"
    result = json.loads(request("POST", url, data, "application/octet-stream", step=step))
    version = result.get("versionNumber")
    print(f"{version_type} place {place_id}: version {version}")
    out = os.environ.get("GITHUB_OUTPUT")
    if out:
        with open(out, "a") as handle:
            handle.write(f"version={version}\n")
    return version


def boot_order():
    """Reads the server start order from src/server/init.server.luau, so the smoke test follows the real game."""
    source = open("src/server/init.server.luau", encoding="utf-8").read()
    modules = dict(re.findall(r"^local (\w+) = require\(Services\.(\w+)\)", source, re.M))
    steps = []
    # Every form the entry point uses to start a service, in file order:
    #   Module.start()                                     (Remotes.init, PlayerData/PlayerService.start)
    #   task.spawn(Module.start)                           (a builder on its own thread)
    #   startService("Name", Module.start)                 (guarded start, since 2.12)
    #   task.spawn(startService, "Name", Module.start)     (guarded builder on its own thread)
    # Until 3.12 only the first two were read, so after the switch to startService() the cloud test
    # started just 3 of ~77 services and still said "passed" (the world census showed 1 part).
    pattern = (
        r"^(task\.spawn\()?"
        r"(?:startService(?:\(|, )\s*\"\w+\",\s*)?"
        r"(\w+)\.(start|init)(?:\(\)|\))"
    )
    for spawned, var, method in re.findall(pattern, source, re.M):
        if var in modules:
            flag = ", true" if spawned else ""
            steps.append(f'{{ "{modules[var]}", "{method}"{flag} }}')
    # every "startService(" line must have been understood, or the test would quietly skip services
    expected = len(re.findall(r"^(?:task\.spawn\()?startService[(,]", source, re.M))
    found = len([s for s in steps if '"start"' in s or '"init"' in s]) - len(
        re.findall(r"^(?:task\.spawn\()?\w+\.(?:start|init)(?:\(\)|\))", source, re.M)
    )
    if found != expected:
        fail(f"smoke: read {found} of {expected} startService() lines from init.server.luau; update boot_order()")
    if len(steps) < 3:
        fail("smoke: could not read the start order from init.server.luau")
    return "local BOOT = {\n\t" + ",\n\t".join(steps) + ",\n}\n"


def smoke(universe_id, place_id, version, main_code=False):
    prelude = "local MAIN_CODE = true\n" if main_code else ""
    script = prelude + boot_order() + open("tests/cloud/smoke.luau", encoding="utf-8").read()
    body = json.dumps({"script": script, "timeout": "300s"}).encode()
    where = f"{BASE}/cloud/v2/universes/{universe_id}/places/{place_id}"
    if version != "latest":
        if not version.isdigit():
            fail("smoke: version must be a number or 'latest'")
        where += f"/versions/{version}"
    # A version saved seconds ago can take a moment to be visible, so 404 is retried here.
    task = json.loads(
        request("POST", f"{where}/luau-execution-session-tasks", body, "application/json", step="smoke", retry_404=True)
    )
    path = task.get("path")
    if not path:
        fail(f"smoke: no task path in response: {json.dumps(task)[:400]}")
    print(f"cloud test started on place {place_id} version {version}")
    deadline = time.time() + 420
    while task.get("state") in (None, "STATE_UNSPECIFIED", "QUEUED", "PROCESSING"):
        if time.time() > deadline:
            fail("smoke: the cloud test did not finish in 7 minutes")
        time.sleep(5)
        task = json.loads(request("GET", f"{BASE}/cloud/v2/{path}", step="smoke", retry_404=True))

    token = ""
    for _ in range(20):
        query = f"maxPageSize=10000&pageToken={token}" if token else "maxPageSize=10000"
        logs = json.loads(request("GET", f"{BASE}/cloud/v2/{path}/logs?{query}", step="smoke"))
        for chunk in logs.get("luauExecutionSessionTaskLogs", []):
            for line in chunk.get("messages", []):
                print(line)
        token = logs.get("nextPageToken") or ""
        if not token:
            break

    if task.get("state") != "COMPLETE":
        err = task.get("error") or {}
        fail(f"smoke: cloud test {task.get('state')}: {err.get('code')} {err.get('message')}")
    results = (task.get("output") or {}).get("results") or [{}]
    summary = results[0] if isinstance(results[0], dict) else {}
    passed, failed, warned = summary.get("passed", 0), summary.get("failed", -1), summary.get("warnings", 0)
    print(f"cloud smoke test: {passed} passed, {failed} failed, {warned} warnings")
    if failed != 0:
        fail(f"cloud smoke test failed ({failed} failures, see the log above)")


def main():
    args = sys.argv[1:]
    if not args:
        fail(__doc__)
    command = args[0]
    if command == "download" and len(args) in (3, 4):
        download(*args[1:])
    elif command == "save" and len(args) == 4:
        upload(args[1], args[2], args[3], "Saved", "save")
    elif command == "publish" and len(args) == 4:
        if os.environ.get("ALLOW_PUBLISH") != "yes":
            fail("publish refused: ALLOW_PUBLISH is not 'yes' (only the manual publish workflow sets it)")
        upload(args[1], args[2], args[3], "Published", "publish")
    elif command == "smoke" and len(args) == 4:
        smoke(args[1], args[2], args[3])
    elif command == "smoke" and len(args) == 5 and args[4] == "--main-code":
        smoke(args[1], args[2], args[3], main_code=True)
    else:
        fail(__doc__)


if __name__ == "__main__":
    main()
