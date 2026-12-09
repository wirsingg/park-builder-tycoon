# 🎡 Park Builder Tycoon

Ein Roblox-Freizeitpark-Tycoon: Jeder Spieler baut auf einem eigenen 40 × 40-Grundstück einen Park, NPC-Gäste fahren mit, essen und zahlen Park-Coins, und man kann die Parks anderer Spieler besuchen.

Dieses Repo enthält den kompletten Luau-Code im **Rojo**-Format. Alle Modelle sind vorerst Platzhalter aus einfachen Roblox-Parts (bunter Spielzeug-Look) und können später durch echte Modelle ersetzt werden.

---

## Was im MVP drin ist

| Bereich | Inhalt |
|---|---|
| Welt | Zentraler Platz mit Brunnen und Blumen, 6 Grundstücke pro Server (2 Reihen à 3). Zu jedem Park führt eine Allee mit großen Bäumen, Blumen, Hecken, Laternen und Blumenbogen; zwischen den Parks Baumreihen, außen herum Wald |
| Wege & Böden | Pflasterweg, Kiesweg, Kopfsteinpflaster, Ziegelmuster, Schachbrett, Holzbohlen, Regenbogenstreifen, Sternfliese, Marmor mit Rosette, Bonbon-Fliesen (PC: gedrückt halten und ziehen zum Malen) |
| Deko | Eiche, Kiefer, Palme, Kirschblütenbaum, Riesen-Eiche (2×2), Hecke, Blumenbeet, Sitzbank, Mülleimer, Laterne, Springbrunnen |
| Namen | Park umbenennen (Eingangsbogen anklicken oder ✏️ im Banner oben), jedes Fahrgeschäft und jeden Stand umbenennen (anklicken → ✏️ Umbenennen). Namen laufen durch den Roblox-Textfilter und werden gespeichert |
| Service | Toilettenhäuschen (Gäste und Spieler gehen hinein, sind 3 Sek. verschwunden, Tür wird rot, dann kommen sie wieder raus), Mülleimer, Aussichtsturm mit Aufzug. Sitzbänke und Mülleimer lassen sich auch direkt auf Wege und Böden stellen, Gäste laufen trotzdem weiter |
| Wasser | Wasser-Pinsel (runde Felder, die beim Malen zu runden Teichen und geschwungenen Bächen verschmelzen), Runder Teich 3×3, Seerosenteich 5×5, Holzbrücke und Steinbogenbrücke (auch über Wasser) |
| Stände | Pommesbude, Popcornwagen, Wurstbude (Currywurst), Burgerladen, Donut-Bäckerei, Pizzastand, Eisstand, Limonadenstand, Milchshake-Bar, jeweils mit Verkäufer hinter der Theke. Spieler kaufen an der Theke („Kaufen“) Essen, halten bis zu 2 Sachen gleichzeitig (rechte + linke Hand). Eigene Hotbar unten zeigt beide Hände mit Icon und Bissen-Anzeige; antippen oder Taste 1/2 = abbeißen (3 Bissen pro Sache). Besucher zahlen an den Parkbesitzer |
| Fahrgeschäfte | Kinderkarussell, Teetassenfahrt, Riesenrad, Autoscooter-Arena, Holzachterbahn, **Inferno Drop** (Robux-Special) |
| Fahren | Echte Sitze, Einsteigen per Knopf („E“ oder antippen), Kamera-Umschalter. Autoscooter selbst steuerbar (Physik), alle anderen als Animation |
| NPC-Gäste | Kommen durch den Eingang, laufen nur über Wege, fahren mit, kaufen Essen, zahlen Coins, zufriedene Gäste erhöhen das Park-Level |
| Währungen | 🪙 Park-Coins (Spielgeld zum Bauen), 💎 Special Coins (Start 10, Aufladen mit ➕ im Shop, damit Baustellen sofort fertigstellen). ℹ️ oben erklärt alle Anzeigen |
| Smileys | Zufriedene Gäste geben 😊, unzufriedene 😞. 100 😊 = +0,5 💎, 100 😞 = −1 💎 |
| Wirtschaft | 5.000 Start-Coins, Bauzeiten laufen auch offline weiter, Offline-Einkommen beim Login (50 %, max. 8 Std.) |
| Park-Level 🏅 | Steigt durch zufriedene Gäste, wird nie ausgegeben und schaltet neue Baupläne frei (z. B. Riesenrad ab Park-Level 40). Jede Baukarte zeigt Preis in 🪙, benötigtes Level und warum etwas gerade nicht baubar ist |
| Baumenü | Übersicht mit großen Kacheln (Wege & Böden, Wasser, Natur & Deko, Essen & Service, Fahrgeschäfte, Abreißen) → Unterkategorien (z. B. Wege · Fliesen & Muster · Brücken) mit „◀ Zurück“ und Pfad-Anzeige |
| Besuchen | Parks auf dem Server, Favoriten, „Zufälliger Park“. Ist der Besitzer offline, wird eine Besuchskopie geladen; Ticket-Coins von Besuchern bekommt der Besitzer trotzdem |
| Preise | Jedes Fahrgeschäft und jeder Stand hat einen Standardpreis; der Besitzer ändert ihn im Antipp-Fenster (− / +, 0 = gratis, bis 3× Standard). Gilt für NPC-Gäste und echte Besucher. Ab 1,5× Standard lassen manche Gäste es aus (💸), günstige Preise machen sie glücklicher. Je 250 eingenommene Coins = +1 Park-Level |
| Robux / Shop | 🛒 Shop mit 3 Reitern: **Park-Coins** (2.500/10.000/30.000/100.000 für 25/79/199/499 R$), **Special Coins** (10/30/80), **Boosts & Pässe**: 2× Einnahmen 30 Min. (59 R$, stapelbar), Gamepasses Doppelte Coins (299), Schnellbau (199, Bauzeiten halbiert), VIP (249, +25 % Einnahmen, +1 💎/Tag), Offline-Tresor (149). Auf jeder Baukarte: fehlen Coins → „🪙 +X für Y R$“, Level zu niedrig → „🔓 Freischalten“ (49 R$ bis Level 30, sonst 149 R$). Inferno Drop (399 R$). Jeder Kauf läuft über den offiziellen Roblox-Kaufdialog mit Preis und Bestätigung |
| Sprache | Deutsch / Englisch umschaltbar (🌐-Knopf) |

Rennen, gemeinsame Gruppenfahrten und Grundstückserweiterungen sind für Version 2 geplant.

---

## In Roblox Studio testen

### Weg A: Mit Rojo (empfohlen, für laufende Änderungen)

1. **Rojo-Plugin installieren:** In Roblox Studio oben auf *Toolbox → Plugins* (oder im Creator Store) nach **„Rojo“** suchen und das Plugin von *rojo-rbx* installieren.
2. **Rojo auf dem PC installieren:** Download unter <https://github.com/rojo-rbx/rojo/releases> (Datei für Windows: `rojo-…-windows-x86_64.zip`, entpacken). Alternativ in VS Code die Erweiterung **„Rojo – Roblox Studio Sync“** installieren, die bringt Rojo mit.
3. **Repo herunterladen:** Auf GitHub *Code → Download ZIP* und entpacken (oder `git clone`).
4. **Server starten:** Im entpackten Ordner eine Eingabeaufforderung öffnen und ausführen:
   ```
   rojo serve
   ```
   (In VS Code: Befehlspalette → *Rojo: Open menu* → *default.project.json* starten.)
5. **Studio verbinden:** In Roblox Studio eine neue **Baseplate** öffnen → Reiter *Plugins* → **Rojo** → **Connect**. Der Code erscheint jetzt in `ReplicatedStorage/Shared`, `ServerScriptService/Server` und `StarterPlayer/StarterPlayerScripts/Client`.
6. **Speichern erlauben:** *Home → Game Settings → Security →* **„Enable Studio Access to API Services“** einschalten. (Dafür muss der Place einmal auf Roblox gespeichert/veröffentlicht sein: *File → Publish to Roblox*.) Ohne das läuft alles, es wird nur nichts gespeichert.
7. **Testen:** Auf **Play** (F5) drücken.

Ändert sich der Code im Repo (z. B. nach einem neuen Update von Claude), lädst du ihn neu herunter bzw. machst `git pull`; solange `rojo serve` läuft und Studio verbunden ist, wird alles automatisch übernommen.

### Weg B: Ohne Rojo (schnell ausprobieren)

Im Repo-Ordner ausführen (Python 3 nötig):
```
python tools/build_rbxlx.py
```
Das erzeugt `ParkBuilderTycoon.rbxlx`. Diese Datei per Doppelklick in Roblox Studio öffnen und auf **Play** drücken. (Alternativ mit Rojo: `rojo build -o ParkBuilderTycoon.rbxlx`.)

---

## So spielt man (Test-Checkliste)

1. Nach dem Start stehst du vor deinem Grundstück. Beim ersten Start erklärt ein Fenster die Währungen. Oben siehst du 🪙 Park-Coins, 💎 Special Coins, 🏅 Park-Level, 👥 Gäste, 🏆 Bewertung und 😊/😞 Smileys; ℹ️ erklärt alles nochmal.
2. **🔨 Bauen → Fahrgeschäfte → Kinderkarussell** wählen und platzieren. Über dem Objekt schweben Knöpfe: ⟲ ⟳ drehen, ✔ platzieren, ✖ abbrechen. Handy: Objekt mit dem Finger ziehen oder auf den Boden tippen. PC: Maus bewegen, Klick, R = drehen, Q = beenden. Im Baumenü wischen oder mit ◀ ▶ blättern.
3. **Wege** vom Eingang (die Startwege sind schon da) bis direkt an das Karussell legen. Ohne Weg kommen keine Gäste hin.
4. Nach 45 Sekunden ist das Karussell fertig, kurz danach kommen die ersten NPC-Gäste und zahlen Coins.
5. Am gelben Schild des Fahrgeschäfts **„Einsteigen“** drücken und mitfahren. 📷 wechselt die Kamera.
6. Eigenes Bauteil anklicken → Fenster mit Status, **Ticketpreis** (nur für echte Besucher), **Sofort fertig** (Robux) und **Abreißen** (50 % zurück).
7. In Studio sind alle Robux-Käufe **kostenlos**, solange in `Config.lua` keine Produkt-IDs eingetragen sind – so kannst du z. B. den Inferno Drop sofort testen.
8. Mehrspieler testen: *Test → Clients and Servers → 2 Players → Start*. Dann über **🧭 Besuchen** den anderen Park besuchen.

---

## Robux-Produkte einrichten (vor der Veröffentlichung)

1. Spiel veröffentlichen (*File → Publish to Roblox*).
2. Im **Creator Dashboard** → dein Spiel → *Monetization*:
   - **Developer Products** anlegen: `Inferno Drop` (399), `10 Special Coins` (49), `30 Special Coins` (129), `80 Special Coins` (299), `2.500 Coins` (25), `10.000 Coins` (79), `30.000 Coins` (199), `100.000 Coins` (499), `2× Boost 30 Min.` (59), `Freischalten klein` (49), `Freischalten groß` (149)
   - **Passes** anlegen: `Offline-Tresor` (149), `Doppelte Coins` (299), `Schnellbau` (199), `VIP` (249)
3. Die IDs in `src/shared/Config.lua` bei `Config.Products` und `Config.GamePasses` eintragen.

Die Robux-Preise der Pakete stehen zusätzlich in `Config.SpecialCoinPacks`, `Config.CoinPacks`, `Config.BOOST_PRODUCT`, `Config.UnlockProducts` und `Config.GamePassInfo` (nur für die Anzeige – der echte Preis kommt aus dem Dashboard, also beide gleich halten). Was Sofort-Fertigstellen in 💎 kostet, steht in `Config.InstantFinishTiers`.

---

## Projektstruktur

```
default.project.json        Rojo-Projekt
src/shared/                 → ReplicatedStorage.Shared (Server + Client)
  Config.lua                Alle Zahlen: Startgeld, Offline-Rate, Robux-IDs …
  Catalog.lua               Baukatalog: Preise, Bauzeiten, Park-Level, Tickets, Menü-Struktur, Kapazität
  Localization.lua          Alle Texte Deutsch/Englisch
  ModelFactory.lua          Platzhalter-Modelle aus Parts
  CoasterTrack.lua          Streckenverlauf der Holzachterbahn
  GridUtil.lua              Raster-Mathematik
  Remotes.lua               Client-Server-Kommunikation
src/server/                 → ServerScriptService.Server
  Main.server.lua           Start, Spieler betreten/verlassen
  Services/DataService      Speichern (DataStore, Sitzungssperre, Autosave)
  Services/PlotService      Welt, Grundstücke, Wegenetz
  Services/BuildService     Bauen, Abreißen, Bau-Timer, Ticketpreise
  Services/RideService      Fahrgeschäfte: Einsteigen, Fahrtzyklus, Animationen
  Services/StallService     Essen kaufen an Ständen
  Services/GuestService     NPC-Gäste
  Services/EconomyService   Coins, Park-Level, Special Coins, Smileys, Offline-Einkommen
  Services/VisitService     Besuchen, Favoriten, Teleports
  Services/MonetizationService  Robux-Käufe
src/client/                 → StarterPlayerScripts.Client
  Main.client.lua
  Controllers/UIController  Komplette Oberfläche
  Controllers/BuildController  Bau-Vorschau, Platzieren, Abreißen
  Controllers/RideController   Kamera, Einsteigen-Knöpfe, Baustellen-Countdown
```

## Spielstand speichern (DataStore)

Der Spielstand wird automatisch gespeichert: alle 60 Sek., beim Verlassen und beim Herunterfahren des Servers. Beim nächsten Login ist alles wieder da: Park mit allen Bauteilen (auch Wasser, Brücken, Böden), Baustellen-Timer, Park-Name, Namen und Preise der Fahrgeschäfte und Stände, Coins, Special Coins, Park-Level, Smileys, gekaufte Specials und Freischaltungen. Gamepasses fragt Roblox bei jedem Login neu ab.

Damit das funktioniert:
1. Spiel einmal veröffentlichen (*File → Publish to Roblox*).
2. *Home → Game Settings → Security → „Enable Studio Access to API Services“* einschalten (nur für Tests in Studio nötig; im echten Spiel läuft es immer).
3. Ohne diese Einstellung zeigt das Spiel „Speichern ist in Studio aus“ und startet jedes Mal neu.

Ein Profil ist immer nur auf einem Server aktiv (Sitzungssperre), damit beim Serverwechsel nichts doppelt oder verloren geht.

## Balancing anpassen

Alle Preise, Bauzeiten und Park-Level-Grenzen stehen in `src/shared/Catalog.lua`, globale Werte (Startgeld, Offline-Anteil, Obergrenze, max. Gäste) in `src/shared/Config.lua`. Das sind erste Vorschläge aus dem Baukatalog.

## Hinweise / bekannte Grenzen des MVP

- Modelle sind Platzhalter. Neue Modelle können eingebaut werden, solange die Namen der beweglichen Teile (`Rotor`, `Horse1…`, `Wheel`, `Gondola1…`, `Car…`, `EntrancePost`) gleich bleiben.
- NPC-Gäste zahlen immer den Standard-Ticketpreis; der einstellbare Preis gilt für echte Besucher.
- Besuchsserver und Teleports funktionieren nur im veröffentlichten Spiel, nicht in Studio.
- Eine Besuchskopie zeigt den letzten gespeicherten Stand des Parks.
