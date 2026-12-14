#!/usr/bin/env python3
"""
Baut aus dem src-Ordner eine Roblox-Place-Datei (.rbxlx), die man direkt in Roblox Studio öffnen kann.
Alternative zu "rojo build", falls Rojo nicht installiert ist.

Aufruf:  python3 tools/build_rbxlx.py [ausgabe.rbxlx]
"""

import os
import sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")

_ref = [0]


def ref():
    _ref[0] += 1
    return "RBX%08d" % _ref[0]


def item(cls, name, children="", source=None):
    props = '<string name="Name">%s</string>' % escape(name)
    if source is not None:
        if "]]>" in source:
            raise ValueError("Quelltext enthält ']]>': " + name)
        props += '<ProtectedString name="Source"><![CDATA[%s]]></ProtectedString>' % source
    return '<Item class="%s" referent="%s"><Properties>%s</Properties>%s</Item>' % (cls, ref(), props, children)


def script_class(filename):
    if filename.endswith(".server.lua"):
        return "Script", filename[: -len(".server.lua")]
    if filename.endswith(".client.lua"):
        return "LocalScript", filename[: -len(".client.lua")]
    return "ModuleScript", filename[: -len(".lua")]


def folder_children(path):
    out = ""
    for entry in sorted(os.listdir(path)):
        full = os.path.join(path, entry)
        if os.path.isdir(full):
            out += item("Folder", entry, folder_children(full))
        elif entry.endswith(".lua"):
            cls, name = script_class(entry)
            with open(full, encoding="utf-8") as f:
                out += item(cls, name, source=f.read())
    return out


def main():
    target = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "ParkBuilderTycoon.rbxlx")
    body = ""
    body += item("ReplicatedStorage", "ReplicatedStorage", item("Folder", "Shared", folder_children(os.path.join(SRC, "shared"))))
    body += item("ServerScriptService", "ServerScriptService", item("Folder", "Server", folder_children(os.path.join(SRC, "server"))))
    body += item(
        "StarterPlayer",
        "StarterPlayer",
        item("StarterPlayerScripts", "StarterPlayerScripts", item("Folder", "Client", folder_children(os.path.join(SRC, "client")))),
    )
    xml = '<roblox version="4">' + body + "</roblox>"
    with open(target, "w", encoding="utf-8") as f:
        f.write(xml)
    print("Geschrieben:", target)
    write_plugin(os.path.join(os.path.dirname(os.path.abspath(target)), "ParkModelBaker.rbxmx"))


def write_plugin(path):
    """Studio-Plugin, das die hochgeladenen Modelle in die Spieldatei einbackt (tools/studio)."""
    with open(os.path.join(ROOT, "tools", "studio", "ParkModelBaker.lua"), encoding="utf-8") as f:
        src = f.read()
    xml = '<roblox version="4">' + item("Script", "ParkModelBaker", source=src) + "</roblox>"
    with open(path, "w", encoding="utf-8") as f:
        f.write(xml)
    print("Geschrieben:", path)


if __name__ == "__main__":
    main()
