#!/usr/bin/env python3
"""
Lädt alle 3D-Modelle (FBX) und die drei Sound-Pakete (OGG) über die Roblox Open Cloud hoch
und trägt die neuen Asset-IDs automatisch in src/shared/AssetIds.lua ein.

Braucht nur Python 3 (keine Zusatzpakete).

Vorbereitung (einmalig, ca. 3 Minuten):
  1. https://create.roblox.com/dashboard/credentials  ->  "Create API Key"
  2. Name z. B. "ParkUpload". Bei "Access Permissions" die API "Assets" hinzufügen und
     "Read" + "Write" anhaken. Bei "Accepted IP Addresses" 0.0.0.0/0 eintragen.
  3. Schlüssel kopieren (wird nur einmal angezeigt!).
  4. Deine Roblox-Benutzer-ID: Profil öffnen, die Zahl in der Adresszeile (roblox.com/users/<ZAHL>/profile).

Aufruf (im Repo-Ordner):
  python tools/upload_assets.py --key DEIN_API_KEY --user DEINE_USER_ID
  python tools/upload_assets.py --key ... --user ... --only sounds      # nur Sounds
  python tools/upload_assets.py --key ... --user ... --only Carousel    # nur ein Modell
  python tools/upload_assets.py --key ... --group GRUPPEN_ID            # falls das Spiel einer Gruppe gehört

Bereits hochgeladene Dateien merkt sich das Skript in tools/uploaded_assets.json und überspringt sie
(mit --force werden sie neu hochgeladen).
Audio-Uploads sind bei Roblox begrenzt (10 pro Monat ohne, 100 mit ID-Verifizierung) - wir brauchen nur 3.
"""

import argparse
import json
import mimetypes
import os
import re
import sys
import time
import urllib.error
import urllib.request
import uuid

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FBX_DIR = os.path.join(ROOT, "tools", "blender", "out", "fbx")
SOUND_DIR = os.path.join(ROOT, "tools", "sounds", "out")
ASSET_LUA = os.path.join(ROOT, "src", "shared", "AssetIds.lua")
STATE_FILE = os.path.join(ROOT, "tools", "uploaded_assets.json")
API = "https://apis.roblox.com/assets/v1"
SOUND_SHEETS = ["Sfx", "Loops", "Music"]


def multipart(fields, file_field, file_path, content_type):
    boundary = "----ParkBuilder" + uuid.uuid4().hex
    parts = []
    for name, value in fields.items():
        parts.append(("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % (boundary, name, value)).encode("utf-8"))
    with open(file_path, "rb") as f:
        data = f.read()
    head = "--%s\r\nContent-Disposition: form-data; name=\"%s\"; filename=\"%s\"\r\nContent-Type: %s\r\n\r\n" % (
        boundary, file_field, os.path.basename(file_path), content_type)
    parts.append(head.encode("utf-8") + data + b"\r\n")
    parts.append(("--%s--\r\n" % boundary).encode("utf-8"))
    return b"".join(parts), "multipart/form-data; boundary=" + boundary


def request(method, url, key, body=None, content_type=None):
    req = urllib.request.Request(url, data=body, method=method)
    req.add_header("x-api-key", key)
    if content_type:
        req.add_header("Content-Type", content_type)
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:
            return json.loads(resp.read().decode("utf-8") or "{}")
    except urllib.error.HTTPError as e:
        text = e.read().decode("utf-8", "replace")
        raise RuntimeError("HTTP %d: %s" % (e.code, text[:500]))


def upload(path, asset_type, name, key, creator, content_type):
    req_json = {
        "assetType": asset_type,
        "displayName": name[:50],
        "description": "Park Builder Tycoon - " + name,
        "creationContext": {"creator": creator},
    }
    body, ctype = multipart({"request": json.dumps(req_json)}, "fileContent", path, content_type)
    op = request("POST", API + "/assets", key, body, ctype)
    op_path = op.get("path") or ("operations/" + op.get("operationId", ""))
    for _ in range(90):
        if op.get("done"):
            break
        time.sleep(2)
        op = request("GET", API + "/" + op_path, key)
    if not op.get("done"):
        raise RuntimeError("Zeitüberschreitung beim Verarbeiten")
    if "error" in op:
        raise RuntimeError(json.dumps(op["error"]))
    asset_id = op.get("response", {}).get("assetId")
    if not asset_id:
        raise RuntimeError("Keine Asset-ID in der Antwort: " + json.dumps(op)[:300])
    return int(asset_id)


def write_lua(models, sounds):
    with open(ASSET_LUA, encoding="utf-8") as f:
        src = f.read()
    for item_id, asset_id in models.items():
        src = re.sub(r"(\n\t%s = )\d+," % re.escape(item_id), r"\g<1>%d," % asset_id, src)
    for sheet, asset_id in sounds.items():
        src = re.sub(r"(\n\t%s = )\d+," % re.escape(sheet), r"\g<1>%d," % asset_id, src)
    with open(ASSET_LUA, "w", encoding="utf-8") as f:
        f.write(src)


def main():
    ap = argparse.ArgumentParser(description="Modelle und Sounds zu Roblox hochladen")
    ap.add_argument("--key", required=True, help="Open-Cloud-API-Schlüssel (Assets: Read + Write)")
    ap.add_argument("--user", help="deine Roblox-Benutzer-ID")
    ap.add_argument("--group", help="Gruppen-ID, falls das Spiel einer Gruppe gehört")
    ap.add_argument("--only", default="all", help="all | models | sounds | <ItemId>")
    ap.add_argument("--force", action="store_true", help="auch bereits hochgeladene Dateien neu hochladen")
    args = ap.parse_args()
    if not args.user and not args.group:
        sys.exit("Bitte --user DEINE_USER_ID (oder --group GRUPPEN_ID) angeben.")
    creator = {"groupId": str(args.group)} if args.group else {"userId": str(args.user)}

    state = {}
    if os.path.exists(STATE_FILE):
        with open(STATE_FILE, encoding="utf-8") as f:
            state = json.load(f)
    state.setdefault("models", {})
    state.setdefault("sounds", {})

    jobs = []
    if args.only in ("all", "models") or os.path.exists(os.path.join(FBX_DIR, args.only + ".fbx")):
        for fn in sorted(os.listdir(FBX_DIR)):
            if fn.endswith(".fbx"):
                item_id = fn[:-4]
                if args.only not in ("all", "models") and item_id != args.only:
                    continue
                jobs.append(("models", item_id, os.path.join(FBX_DIR, fn), "Model", "model/fbx"))
    if args.only in ("all", "sounds"):
        for sheet in SOUND_SHEETS:
            jobs.append(("sounds", sheet, os.path.join(SOUND_DIR, sheet + ".ogg"), "Audio", "audio/ogg"))

    errors = 0
    for kind, name, path, asset_type, ctype in jobs:
        if not os.path.exists(path):
            print("  fehlt:", path)
            errors += 1
            continue
        if not args.force and name in state[kind]:
            print("  %-14s schon hochgeladen (%d)" % (name, state[kind][name]))
            continue
        print("  %-14s lade hoch ..." % name, end="", flush=True)
        try:
            asset_id = upload(path, asset_type, "Park " + name, args.key, creator, ctype)
        except Exception as e:  # noqa: BLE001
            print(" FEHLER:", e)
            errors += 1
            continue
        state[kind][name] = asset_id
        print(" ok ->", asset_id)
        with open(STATE_FILE, "w", encoding="utf-8") as f:
            json.dump(state, f, indent=2)
        write_lua(state["models"], state["sounds"])

    write_lua(state["models"], state["sounds"])
    print()
    print("Fertig. %d Modelle und %d Sound-Pakete stehen jetzt in src/shared/AssetIds.lua." % (len(state["models"]), len(state["sounds"])))
    if errors:
        print("%d Fehler - Skript einfach nochmal starten, fertige Dateien werden übersprungen." % errors)
    print("Danach: python tools/build_rbxlx.py  (oder Rojo) und in Studio testen.")


if __name__ == "__main__":
    main()
