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
# Sound-Pakete: Version 2 (harmonisches Klangkonzept) wird hochgeladen; die alten Namen
# bleiben hier nur, damit schon bekannte IDs erkannt werden.
UPLOAD_SHEETS = ["Sfx2", "Loops2", "Music2"]
SOUND_SHEETS = ["Sfx", "Loops", "Music", "Ambient"] + UPLOAD_SHEETS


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
    started = time.time()
    while not op.get("done"):
        waited = int(time.time() - started)
        # Statuszeile, die sich alle 2 Sekunden aktualisiert (damit man sieht, dass es weitergeht)
        print("\r      Roblox verarbeitet die Datei ... %3d s   " % waited, end="", flush=True)
        if waited > 240:
            print()
            raise RuntimeError("Roblox hat nach 4 Minuten nicht geantwortet (Zeitüberschreitung). Später nochmal starten.")
        time.sleep(2)
        op = request("GET", API + "/" + op_path, key)
    print("\r      Roblox verarbeitet die Datei ... fertig nach %d s   " % int(time.time() - started))
    if "error" in op:
        raise RuntimeError(json.dumps(op["error"]))
    asset_id = op.get("response", {}).get("assetId")
    if not asset_id:
        raise RuntimeError("Keine Asset-ID in der Antwort: " + json.dumps(op)[:300])
    return int(asset_id)


DEFAULT_USER_ID = "8995861677"  # Roblox-Konto, unter dem die ersten Modelle hochgeladen wurden


def clean_key(key):
    """Leerzeichen/Zeilenumbrüche entfernen; doppelt eingefügten Schlüssel auf einen kürzen."""
    key = "".join((key or "").split())
    n = len(key)
    for size in range(1, n // 2 + 1):
        if n % size == 0 and key[:size] * (n // size) == key:
            return key[:size]
    return key


# In dieser Runde neu gebaute Modelle: alte IDs aus älteren Projekt-Ordnern NICHT übernehmen,
# damit die neue Fassung hochgeladen wird (Mülleimer mit Deckel, verbindbare Beete/Brücken, neue Rutsche).
# Name -> Runde. Steht in AssetIds.lua noch 0, wird neu hochgeladen, auch wenn ein alter Upload bekannt ist.
REBUILT = {
    "Bin": 5, "FlowerBed": 5, "BridgeWood": 5, "BridgeStone": 5, "WaterSlide": 5,
    # Runde 6: Hecke verbindbar, Autos mit drehenden Rädern, Motorgeräusche im Paket Loops2
    "Hedge": 6, "CarHatch": 6, "CarSedan": 6, "CarVan": 6, "CarSUV": 6, "Loops2": 6,
    # Runde 7: Kartbahn 25 % größer, alles mitgewachsen (alte 64x48-Fassung darf nicht wiederverwendet werden)
    "KartTrack": 7,
    # Runde 7: realistischere Berge (Grate, Bergwiese, Fels, Schnee, Nadelwald)
    "MountainA": 7, "MountainB": 7, "MountainC": 7,
}
# IDs der alten Fassungen: stehen sie noch irgendwo (z. B. in uploaded_assets.json), wird neu hochgeladen
OUTDATED_IDS = {94111390154523, 106777757202096, 83190656325886, 72303511012511, 77290733055277}


def import_old_ids(state):
    """Sucht neben diesem Ordner (Desktop, Downloads, Dokumente ...) nach alten Projekt-Kopien
    und übernimmt deren hochgeladene IDs, damit nichts doppelt hochgeladen wird."""
    roots = set()
    here = os.path.abspath(ROOT)
    for up in (os.path.dirname(here), os.path.dirname(os.path.dirname(here))):
        roots.add(up)
    home = os.path.expanduser("~")
    for sub in ("Desktop", "Downloads", "Documents", "Dokumente", os.path.join("OneDrive", "Desktop"), os.path.join("OneDrive", "Dokumente")):
        roots.add(os.path.join(home, sub))
    found = 0
    seen = set()
    t0 = time.time()
    for root in roots:
        if not os.path.isdir(root):
            continue
        for dirpath, dirnames, filenames in os.walk(root):
            if time.time() - t0 > 20:
                print("  (Suche nach 20 s beendet)")
                return found
            depth = dirpath[len(root):].count(os.sep)
            if depth > 4:
                dirnames[:] = []
                continue
            dirnames[:] = [d for d in dirnames if not d.startswith(".") and d not in ("node_modules", "out", "AppData")]
            if os.path.abspath(dirpath).startswith(here):
                continue
            for fn in filenames:
                path = os.path.join(dirpath, fn)
                if path in seen:
                    continue
                if fn == "uploaded_assets.json":
                    seen.add(path)
                    try:
                        with open(path, encoding="utf-8") as f:
                            old = json.load(f)
                        for kind in ("models", "sounds"):
                            for name, num in (old.get(kind) or {}).items():
                                if int(num) > 0 and name not in state[kind] and name not in REBUILT:
                                    state[kind][name] = int(num)
                                    found += 1
                    except Exception:  # noqa: BLE001
                        pass
                elif fn == "AssetIds.lua" and dirpath.endswith(os.path.join("src", "shared")):
                    seen.add(path)
                    try:
                        with open(path, encoding="utf-8") as f:
                            lua = f.read()
                        for name, num in re.findall(r"\n\t(\w+) = (\d+),", lua):
                            kind = "sounds" if name in SOUND_SHEETS else "models"
                            if int(num) > 0 and name not in state[kind] and name not in REBUILT:
                                state[kind][name] = int(num)
                                found += 1
                    except Exception:  # noqa: BLE001
                        pass
    return found


def install_plugin():
    """Kopiert das Studio-Plugin 'Modelle einbacken' in den Plugin-Ordner von Roblox Studio (Windows)."""
    src = os.path.join(ROOT, "ParkModelBaker.rbxmx")
    base = os.environ.get("LOCALAPPDATA")
    if not (base and os.path.exists(src)):
        return
    dest_dir = os.path.join(base, "Roblox", "Plugins")
    try:
        os.makedirs(dest_dir, exist_ok=True)
        import shutil
        shutil.copyfile(src, os.path.join(dest_dir, "ParkModelBaker.rbxmx"))
        print("Studio-Plugin 'Modelle einbacken' installiert (Studio bitte neu starten).")
    except Exception as e:  # noqa: BLE001
        print("Plugin konnte nicht installiert werden:", e)


def introspect_user(key):
    """Fragt Roblox, zu welchem Konto der Schlüssel gehört (klappt nicht immer, dann wird gefragt)."""
    try:
        req = urllib.request.Request("https://apis.roblox.com/api-keys/v1/introspect",
                                     data=json.dumps({"apiKey": key}).encode("utf-8"), method="POST")
        req.add_header("Content-Type", "application/json")
        with urllib.request.urlopen(req, timeout=30) as resp:
            data = json.loads(resp.read().decode("utf-8") or "{}")
        uid = data.get("authorizedUserId") or data.get("ownerId")
        return str(uid) if uid else None
    except Exception:  # noqa: BLE001
        return None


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
    ap.add_argument("--key", help="Open-Cloud-API-Schlüssel (Assets: Read + Write); fehlt er, wird gefragt")
    ap.add_argument("--user", help="deine Roblox-Benutzer-ID")
    ap.add_argument("--group", help="Gruppen-ID, falls das Spiel einer Gruppe gehört")
    ap.add_argument("--only", default="all", help="all | models | sounds | <ItemId>")
    ap.add_argument("--force", action="store_true", help="auch bereits hochgeladene Dateien neu hochladen")
    ap.add_argument("--no-build", action="store_true", help="danach KEINE neue .rbxlx bauen")
    args = ap.parse_args()
    if args.key:
        args.key = clean_key(args.key)
    tries = 0
    while not args.key and tries < 3:
        import getpass
        tries += 1
        print("Füge deinen Roblox-API-Schlüssel ein (Strg+V ODER Rechtsklick, nur EINMAL) und drück Enter.")
        print("(Der Schlüssel wird aus Sicherheitsgründen NICHT angezeigt, das ist normal.)")
        args.key = clean_key(getpass.getpass("> "))
        if args.key:
            print("Schlüssel erhalten (%d Zeichen)." % len(args.key))
    if not args.key:
        sys.exit("Kein Schlüssel eingegeben.")
    if not args.user and not args.group:
        args.user = introspect_user(args.key)
        if args.user:
            print("Dein Roblox-Konto wurde erkannt (Benutzer-ID %s)." % args.user)
    while not args.user and not args.group:
        print("Gib deine Roblox-Benutzer-ID ein (NUR die Zahl aus deiner Profiladresse,")
        print("z. B. roblox.com/users/123456789/profile -> 123456789).")
        print("Einfach Enter drücken = %s" % DEFAULT_USER_ID)
        entered = input("> ").strip() or DEFAULT_USER_ID
        if entered.isdigit() and 3 <= len(entered) <= 14:
            args.user = entered
        else:
            print("  Das ist keine Benutzer-ID (nur Ziffern erlaubt, NICHT den Schlüssel einfügen). Nochmal:")
    creator = {"groupId": str(args.group)} if args.group else {"userId": str(args.user)}

    state = {}
    if os.path.exists(STATE_FILE):
        with open(STATE_FILE, encoding="utf-8") as f:
            state = json.load(f)
    state.setdefault("models", {})
    state.setdefault("sounds", {})
    # Schon in AssetIds.lua eingetragene IDs gelten als hochgeladen (kein doppelter Upload)
    with open(ASSET_LUA, encoding="utf-8") as f:
        lua = f.read()
    repo_ids = {name: int(num) for name, num in re.findall(r"\n\t(\w+) = (\d+),", lua)}
    state.setdefault("rev", {})
    for name, rev in REBUILT.items():
        if repo_ids.get(name, 0) == 0 and state["rev"].get(name, 0) < rev:
            for kind in ("models", "sounds"):
                state[kind].pop(name, None)
    for name, num in repo_ids.items():
        if num > 0:
            kind = "sounds" if name in SOUND_SHEETS else "models"
            state[kind].setdefault(name, num)
    for name in list(state["models"]):
        if int(state["models"][name]) in OUTDATED_IDS:
            del state["models"][name]
    # IDs aus älteren Projekt-Ordnern übernehmen (z. B. Desktop\ParkBuilderTycoon-Projekt\...)
    print("Schritt 1: Suche ältere Projekt-Ordner mit schon hochgeladenen Modellen ...", flush=True)
    imported = import_old_ids(state)
    if imported:
        print("Aus einem älteren Projekt-Ordner übernommen: %d bereits hochgeladene IDs." % imported)
        write_lua(state["models"], state["sounds"])

    jobs = []
    if args.only in ("all", "models") or os.path.exists(os.path.join(FBX_DIR, args.only + ".fbx")):
        for fn in sorted(os.listdir(FBX_DIR)):
            if fn.endswith(".fbx"):
                item_id = fn[:-4]
                if args.only not in ("all", "models") and item_id != args.only:
                    continue
                jobs.append(("models", item_id, os.path.join(FBX_DIR, fn), "Model", "model/fbx"))
    if args.only in ("all", "sounds"):
        for sheet in UPLOAD_SHEETS:
            jobs.append(("sounds", sheet, os.path.join(SOUND_DIR, sheet + ".ogg"), "Audio", "audio/ogg"))

    errors = 0
    uploaded_now = 0
    first_error = None
    todo = [j for j in jobs if args.force or j[1] not in state[j[0]]]
    print()
    print("Schritt 2: Hochladen. %d von %d Dateien sind schon hochgeladen, %d fehlen noch." % (len(jobs) - len(todo), len(jobs), len(todo)))
    print("          Pro Datei meist 10-60 Sekunden. Die Sekunden zählen hoch, solange Roblox arbeitet.")
    print()
    t_all = time.time()
    n_done = 0
    for kind, name, path, asset_type, ctype in jobs:
        if not os.path.exists(path):
            print("  fehlt:", path)
            errors += 1
            continue
        if not args.force and name in state[kind]:
            print("  %-14s schon hochgeladen (%d)" % (name, state[kind][name]))
            continue
        n_done += 1
        print("  [%d/%d] %-14s %.1f MB wird hochgeladen ... (bisher %d s)" % (n_done, len(todo), name, os.path.getsize(path) / 1e6, int(time.time() - t_all)), flush=True)
        try:
            asset_id = upload(path, asset_type, "Park " + name, args.key, creator, ctype)
        except Exception as e:  # noqa: BLE001
            print("      FEHLER:", e)
            errors += 1
            first_error = first_error or str(e)
            if errors >= 2 and uploaded_now == 0:
                print("  -> Abbruch: schon die ersten Uploads schlagen fehl, siehe Hinweis unten.")
                break
            continue
        state[kind][name] = asset_id
        state.setdefault("rev", {})[name] = REBUILT.get(name, 0)
        uploaded_now += 1
        print("      ok -> ID %d" % asset_id)
        with open(STATE_FILE, "w", encoding="utf-8") as f:
            json.dump(state, f, indent=2)
        write_lua(state["models"], state["sounds"])

    write_lua(state["models"], state["sounds"])
    print()
    if not args.no_build:
        import subprocess
        out = os.path.join(ROOT, "ParkBuilderTycoon.rbxlx")
        subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build_rbxlx.py"), out], check=False)
        install_plugin()
        print()
        print("NEUE SPIELDATEI: " + out)
        print()
        print("SO KOMMT ES INS LIVE-SPIEL (wichtig, sonst sieht es live anders aus als in Studio):")
        print("  1. Roblox Studio ganz schließen und diese Datei per Doppelklick öffnen.")
        print("  2. Ca. 1 Minute warten. Unten im Ausgabe-Fenster erscheint:")
        print("     '[Park-Modelle] FERTIG: ... Modelle eingebacken'  (Ansicht > Ausgabe, falls nicht sichtbar)")
        print("  3. Datei > In Roblox veröffentlichen (über dein bestehendes Spiel).")
        print("  4. Im Live-Spiel F9 drücken > 'Server': dort steht '[MeshLibrary] ... Modelle bereit'.")

    ok = len(state["models"]) > 0 and errors == 0
    print("=" * 60)
    if ok:
        print("  ALLES HOCHGELADEN: %d Modelle, %d Sound-Pakete" % (len(state["models"]), len(state["sounds"])))
    else:
        print("  !!! HAT NICHT GEKLAPPT !!!  (%d Fehler, %d Modelle hochgeladen)" % (errors, len(state["models"])))
        if first_error:
            print("  Erster Fehler: " + first_error[:300])
            if "401" in first_error:
                print("  -> Der API-Schlüssel ist falsch oder abgelaufen. Neuen Schlüssel anlegen.")
            elif "403" in first_error:
                print("  -> Dem Schlüssel fehlt 'Assets' mit Read + Write, oder bei den IP-Adressen")
                print("     steht nicht 0.0.0.0/0. Beides im Creator Dashboard prüfen.")
            elif "502" in first_error or "400" in first_error:
                print("  -> Meist ist die Benutzer-ID falsch (z. B. der Schlüssel statt der Zahl eingegeben)")
                print("     oder der Schlüssel wurde doppelt eingefügt. Nochmal starten, bei der ID einfach Enter.")
            elif "400" in first_error:
                print("  -> Benutzer-ID falsch? Es muss die Zahl aus deiner Profiladresse sein.")
        print("  Bitte einen Screenshot von diesem Fenster an Claude schicken.")
    print("=" * 60)
    if errors:
        print("Tipp: Skript einfach nochmal starten, Fertiges wird übersprungen.")

if __name__ == "__main__":
    main()
