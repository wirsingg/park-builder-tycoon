# 🎡 Park Builder Tycoon

Ein Roblox-Freizeitpark-Tycoon: Jeder Spieler baut auf einem eigenen 40 × 40-Grundstück einen Park, NPC-Gäste fahren mit, essen und zahlen Park-Coins, und man kann die Parks anderer Spieler besuchen.

Dieses Repo enthält den kompletten Luau-Code im **Rojo**-Format, dazu 44 detaillierte 3D-Modelle mit Texturen (Blender) und ein Sound-Paket. Ohne hochgeladene Modelle zeigt das Spiel einfache Platzhalter aus Roblox-Parts (siehe „3D-Modelle und Sounds hochladen“).

---

## Was im MVP drin ist

| Bereich | Inhalt |
|---|---|
| Welt | Zentraler Platz mit Brunnen und Blumen, 6 Grundstücke pro Server (2 Reihen à 3). Zu jedem Park führt eine Allee mit großen Bäumen, Blumen, Hecken, Laternen und Blumenbogen; zwischen den Parks Baumreihen, außen herum Wald |
| Wege & Böden | Pflasterweg, Kiesweg, Kopfsteinpflaster, Ziegelmuster, Schachbrett, Holzbohlen, Regenbogenstreifen, Sternfliese, Marmor mit Rosette, Bonbon-Fliesen (PC: gedrückt halten und ziehen zum Malen) |
| Deko | Eiche, Kiefer, Palme, Kirschblütenbaum, Riesen-Eiche (2×2), Hecke, Blumenbeet, Sitzbank, Mülleimer, Laterne, Springbrunnen |
| Namen | Park umbenennen: solange der Park noch keinen Namen hat, über ✏️ im Banner oben; danach verschwindet der Knopf und der Name lässt sich nur noch am Eingangsbogen ändern (anklicken/antippen). jedes Fahrgeschäft und jeden Stand umbenennen (anklicken → ✏️ Umbenennen). Namen laufen durch den Roblox-Textfilter und werden gespeichert |
| Sauberkeit | Gäste werfen Müll in Mülleimer in der Nähe (3 Felder, der Deckel klappt dabei auf), sonst auf den Weg. Müll stört Gäste (🤢, mehr 😞) und senkt Bewertung und 💚 Wohlfühlen. Müll antippen = aufheben (+2 🪙) |
| Hausmeister | Jedes Hausmeister-Häuschen schickt einen Hausmeister (orange Weste, Besen) los: er läuft über die Wege zum Müll, hebt ihn auf (bis 3 Stück) und bringt ihn zum nächsten Mülleimer. Ab je 120 Wegfeldern braucht der Park einen weiteren Hausmeister – im Häuschen antippen → „👷 + Hausmeister einstellen“ (2.000 / 4.000 🪙, max. 3 pro Häuschen). Fehlende Hausmeister ziehen 💚 ab |
| Wohlfühlen 💚 | Grundwert 55 + bis zu 45 durch Deko (Bäume, Blumenbeete, Brunnen, Teiche, Bänke, Laternen). Größerer Park = mehr Deko nötig. Antippen der 💚-Anzeige öffnet ein Fenster mit Fortschrittsbalken und allen Abzügen. Hohes 💚 macht Gäste direkt glücklicher |
| Verbinden | Blumenbeete nebeneinander verschmelzen zu einem großen Beet, Brücken nebeneinander zu einer breiten Brücke (gemeinsame Ränder/Geländer verschwinden) |
| Autoscooter | Jederzeit einsteigen, jedes Ticket = 60 Sek. Fahrzeit |
| Riesenrutsche | 5 Bahnen nebeneinander. „Allein rutschen“ startet nach 1,5 Sek.; „Gruppe rutschen 🎉“ sammelt bis zu 5 Leute (Anzeige 🎉 x/5 mit Countdown, max. 10 Sek., „🚀 Los!“ startet sofort). NPCs rutschen auch, gern in Gruppen. Platzhalter-Modell (noch kein Blender-Mesh) |
| Wasserrutsche | 2 geschlängelte Bahnen mit Schwimmreifen, Platsch ins Becken; allein oder als Gruppe wie die Riesenrutsche |
| Wildwasserbahn | 3 Baumstamm-Boote fahren durch den Kanal, Lifthügel mit Felsen, große Abfahrt mit Platsch-Fontäne |
| Café & Restaurant | Café-Stand (Kaffee). Restaurant ist begehbar: Essen an der Theke kaufen und an einen der 8 Plätze setzen; NPC-Gäste setzen sich auch an die Tische |
| Luftballonstand | 🎈 Bunte Ballons an der Theke kaufen. Der Ballon schwebt an einer echten Schnur über der Hand, wackelt beim Laufen und pendelt im Wind; in der Hotbar antippen (oder 1/2) = loslassen, er steigt in den Himmel (kein Müll). NPC-Gäste kaufen auch Ballons, tragen sie herum und werden fröhlicher |
| Maskottchen | 🧸-Knopf rechts: 3 eigene Maskottchen, alle freigeschalteten laufen gleichzeitig herum – Sunny die Sonne (gratis ab Park-Level 2), Bruno der Bär (Level 8 + 5.000 🪙 oder 99 R$), Cloudy das Wolkenschaf (Level 15 + 25.000 🪙 oder 149 R$). Eins davon hüpft über die Wege deines Parks, winkt und macht Gäste in der Nähe froh (😍). Auch Besucher sehen es |
| Maskottchen-Quiz | Maskottchen ansprechen („Quiz spielen“) → Frage für Grundschüler: Rechnen (Plus/Minus bis 100, Einmaleins) oder Lückensatz mit 4 Wörtern (z. B. „Ich gehe mit meinem ___ Gassi.“ → Hund / Tisch / Wolke / Löffel). 4 große Antwort-Knöpfe. Richtig = 🎈 Luftballon, 🍭 Zuckerwatte oder 10–25 🪙 (Coins, wenn beide Hände voll sind). Danach 30 Sek. Pause (nach falscher Antwort 10 Sek.) |
| Neue Fahrgeschäfte | 🐸 Frosch-Hüpfturm (klein, Sitzring hüpft am Mast hoch), ⛵ Schaukelschiff (Boot schaukelt bis 60°), 🌀 **Himmels-Kettenkarussell** (Robux-Special 449 R$: fährt am Turm hoch, dreht sich, 12 Gondeln fliegen nach außen) |
| Große Kartbahn | 🏎️ **Robux-Special 499 R$** (oder 75.000 🪙 als Special). 20×16 Felder (80×64 Studs, breite Fahrbahn; Eingang, Tuning-Kiosk und Start/Ziel liegen alle vorne): kurvige Asphaltstrecke mit Randsteinen und rot-weißer **Bande** (man bleibt auf der Strecke, wer rausfliegt, wird zurückgesetzt), Start-/Ziel-Brücke mit Ampel, Boxengasse mit **Tuning-Werkstatt** 🔧, Tribüne mit 18 Sitzplätzen, **Bestzeiten-Würfel** hoch auf einem Mast, von allen 4 Seiten lesbar (schnellste Runde je Spieler auf diesem Server) und 6 Karts. Am Eingang: „Allein fahren“ (3 Min. Training, jede Runde wird gestoppt) oder „Rennen fahren“ (2–6 Spieler, 20 Sek. Startaufstellung oder 🚀 Los!, Ampel, 3 Runden, Coins für die Plätze 60/40/25/15/10/10). Steuern: WASD/Pfeile, Handy-Joystick, Gamepad. Aussteigen jederzeit mit E/🚪. Räder rollen mit, Vorderräder lenken ein, in schnellen Kurven rutscht das Kart leicht (bessere Reifen = mehr Grip). NPC-Gäste zahlen Ticket und drehen 2 Runden auf der Ideallinie (ohne Kollision, lassen immer Karts frei; Rennen sind nur für Spieler) |
| Kart-Tuning | 🔧 an der Werkstatt: Motor 50/100/150/200 ccm (6/9/12/15 PS, bis 48/54/60/67 km/h, 0/2.500/7.500/20.000 🪙, Stufe 4 auch für 149 R$), Reifen Standard/Sport/Rennslicks (Grip 100/112/125 %, 0/2.000/6.000 🪙), 8 Lackierungen (Rot/Blau gratis, bis Gold 8.000 🪙). Gekauftes bleibt für immer und gilt auf jeder Kartbahn |
| Hecken | Nebeneinander gebaute Hecken wachsen zu einer großen Hecke zusammen (wie Blumenbeete und Brücken) |
| Bowlingbahn | 2 Bahnen. „Allein bowlen“ oder „Mit Freunden bowlen 🎉“ (bis 4 Spieler, abwechselnd, „🚀 Los!“). Ziel-Leiste mit pendelndem Pfeil + großer „Werfen!“-Knopf (Handy-tauglich). 5 Runden × 2 Würfe, Strike +10, Spare +5, Anzeigetafel über der Bahn |
| Fahrgeschäfte allgemein | Fahrt startet spätestens 2 Sek. nach dem Einsteigen. Aussteigen jederzeit mit E oder dem großen 🚪-Knopf (Handy), man landet immer sicher vor dem Eingang |
| Ton-Menü | 🔊 oben: Hintergrundmusik, Fahrgeschäfte und Effekte getrennt regeln (−/+ oder auf den Balken tippen/ziehen), wird gespeichert |
| Musik | Ruhige, entspannte Hintergrundmusik (Paket „Ambient“, einmal hochladen: `python tools/upload_assets.py --only sounds`) |
| Service | Toilettenhäuschen (Gäste und Spieler gehen hinein, sind 3 Sek. verschwunden, Tür wird rot, dann kommen sie wieder raus), Mülleimer, Aussichtsturm mit Aufzug. Sitzbänke, Mülleimer und Laternen lassen sich auch direkt auf Wege und Böden stellen, Gäste laufen trotzdem weiter |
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
| Robux / Shop | 🛒 Shop mit 3 Reitern: **Park-Coins** (500 / 2.500 / 8.000 / 20.000 / 50.000 für 99 / 449 / 1.299 / 2.899 / 6.499 R$, ≈ 1 / 5 / 15 / 35 / 79 € – größere Pakete mit Bonus), **Special Coins** (10/30/80), **Boosts & Pässe**: 2× Einnahmen 30 Min. (59 R$, stapelbar), Gamepasses Doppelte Coins (299), Schnellbau (199, Bauzeiten halbiert), VIP (249, +25 % Einnahmen, +1 💎/Tag), Offline-Tresor (149). Auf jeder Baukarte: fehlen Coins → „🪙 +X für Y R$“, Level zu niedrig → „🔓 Freischalten“ (49 R$ bis Level 30, sonst 149 R$). Inferno Drop (399 R$). Jeder Kauf läuft über den offiziellen Roblox-Kaufdialog mit Preis und Bestätigung |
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
   - **Developer Products** anlegen: `Inferno Drop` (399), `10 Special Coins` (49), `30 Special Coins` (129), `80 Special Coins` (299), `500 Coins` (99), `2.500 Coins` (449), `8.000 Coins` (1299), `20.000 Coins` (2899), `50.000 Coins` (6499), `2× Boost 30 Min.` (59), `Freischalten klein` (49), `Freischalten groß` (149), `Maskottchen Bruno` (99), `Maskottchen Cloudy` (149), `Himmels-Kettenkarussell` (449), `Große Kartbahn` (499), `Kart-Motor 200 ccm` (149)
   - **Passes** anlegen: `Offline-Tresor` (149), `Doppelte Coins` (299), `Schnellbau` (199), `VIP` (249)
3. Die IDs in `src/shared/Config.lua` bei `Config.Products` und `Config.GamePasses` eintragen.

Die Robux-Preise der Pakete stehen zusätzlich in `Config.SpecialCoinPacks`, `Config.CoinPacks`, `Config.BOOST_PRODUCT`, `Config.UnlockProducts` und `Config.GamePassInfo` (nur für die Anzeige – der echte Preis kommt aus dem Dashboard, also beide gleich halten). Was Sofort-Fertigstellen in 💎 kostet, steht in `Config.InstantFinishTiers`.

---

## 3D-Modelle und Sounds hochladen (detaillierte Optik + Geräusche)

Im Repo liegen **44 detaillierte 3D-Modelle** (alle Fahrgeschäfte, Stände, Toilette, Aussichtsturm, Eingang, Bäume, Deko, Wasser, Brücken, Wege) als FBX mit eingebauten Texturen (Holz, Metall, Ziegel, Stein, Laub …) in `tools/blender/out/fbx/`, und ein **Sound-Paket** mit 51 Geräuschen und 4 Musikstücken in `tools/sounds/out/` (`Sfx.ogg`, `Loops.ogg`, `Music.ogg`).
Solange nichts hochgeladen ist, läuft das Spiel wie bisher mit den Platzhaltern und ohne Ton. Sobald die Asset-IDs in `src/shared/AssetIds.lua` stehen, tauscht das Spiel die Optik automatisch aus und spielt die Sounds.

### Weg 1 (empfohlen): Doppelklick auf SPIEL-AKTUALISIEREN.bat (Windows)

1. **API-Schlüssel anlegen** (einmalig, ca. 2 Minuten): <https://create.roblox.com/dashboard/credentials> öffnen → *Create API Key* → Name „ParkUpload“ → unter *Access Permissions* bei *Select API System* **Assets** wählen → *Add API System* → **Read** und **Write** anhaken → bei *Accepted IP Addresses* `0.0.0.0/0` eintragen → *Save & Generate Key* → *Copy Key to Clipboard*. (Der Schlüssel wird nur einmal angezeigt.)
2. Im entpackten Projektordner **`SPIEL-AKTUALISIEREN.bat` doppelklicken.** Fehlt Python, wird es automatisch installiert; dann die Datei einfach noch einmal doppelklicken.
3. Wenn das Fenster fragt: **Strg+V** oder **Rechtsklick** (fügt den Schlüssel ein; er wird absichtlich nicht angezeigt) → **Enter**. Fragt es nach deiner Benutzer-ID: das ist die Zahl in deiner Profiladresse `roblox.com/users/<ZAHL>/profile`.
4. Warten, bis alles hochgeladen ist (ein paar Minuten, 47 Dateien). Das Skript trägt alle IDs selbst ein und baut am Ende die neue **`ParkBuilderTycoon.rbxlx`** im selben Ordner.
5. Diese Datei in Roblox Studio öffnen und auf **Play** drücken. In der Ausgabe steht „[MeshLibrary] 44 detaillierte Modelle bereit“.

Bricht etwas ab: einfach nochmal doppelklicken, Fertiges wird übersprungen. Ohne Windows geht dasselbe mit `python tools/upload_assets.py`.

Wichtig: Das Spiel muss **dir** gehören (oder mit `--group GRUPPEN_ID` der Gruppe), sonst darf es die Modelle nicht laden. Audio-Uploads sind bei Roblox auf 10 pro Monat begrenzt (ohne Ausweis-Verifizierung) – wir brauchen nur 3.

### Weg 2: Von Hand in Studio

1. *Home → Import 3D* (3D-Importer) → eine FBX-Datei aus `tools/blender/out/fbx/` wählen → *Import*. Den Namen so lassen, wie die Datei heißt (z. B. `Carousel`).
2. Im Explorer unter **ReplicatedStorage** einen Ordner **ParkModels** anlegen und das importierte Modell hineinziehen. Fertig – das Spiel nimmt es automatisch (keine ID nötig).
   *(Dauerhafter: Modell rechtsklicken → „Save to Roblox“ und die Asset-ID in `AssetIds.lua` eintragen. Dann übersteht es auch ein neues Erzeugen der .rbxlx-Datei.)*
3. Sounds: *Home → Toolbox → Audio-Symbol → Import* bzw. über den *Asset Manager → Bulk Import* die drei Dateien `Sfx.ogg`, `Loops.ogg`, `Music.ogg` hochladen, jeweils Rechtsklick → *Copy Asset ID* und bei `AssetIds.SoundSheets` eintragen.

### Was man hört (und wo es eingestellt wird)

| Wann | Sound |
|---|---|
| Jeder Knopf, Fenster, Fehler-/Info-Meldung | Klick, Fehler-Ton, Hinweis-Ton |
| Bauen / fertig / abreißen | Holz-Klopfen bzw. Plopp (Wege), Baustellenlärm während der Bauzeit, Glockenspiel wenn fertig, Krachen beim Abriss |
| Coins bekommen, 💎, Park-Level steigt, Robux-Kauf | Münz-Klimpern, Funkeln, Fanfare, Kassenklingeln |
| Essen/Getränk kaufen, essen, trinken | Kasse am Stand, Knuspern bzw. Schlürfen, an Pommes/Burger/Wurst/Pizza brutzelt es |
| Toilette | Tür auf, Tür zu, Spülung, Tür auf |
| Aussichtsturm | Aufzug-Gong unten und oben |
| Fahrgeschäfte | Startglocke/Hupe, Motor, eigene Melodie (Karussell-Drehorgel, Teetassen-Spieluhr, Riesenrad), Bremse; Achterbahn: Kettenlift-Klacken, Rollen, **Schreie in den Abfahrten**; Inferno Drop: Lift, Auslösen, Schreie, Lava-Brodeln; Autoscooter: Summen und **Rums bei Zusammenstößen** |
| Atmosphäre | Parkmusik, Menschenmenge (lauter je mehr Gäste), Vögel in Bäumen, Plätschern an Teichen/Brunnen |

- Lautstärken, Reichweiten und Tonhöhen-Variation: `src/shared/SoundConfig.lua`.
- Einen Sound gegen einen aus dem Creator Store tauschen: in `SoundConfig.Override` eintragen, z. B. `coin = "rbxassetid://123…"`.
- 🔊-Knopf oben: alles an → Musik aus → alles aus.
- Die Sounds sind zum Teil CC0-Aufnahmen von Kenney (www.kenney.nl), der Rest ist selbst erzeugt (`tools/sounds/build_soundpack.py`) – alles frei verwendbar.

### Modelle ändern

Die Modelle werden komplett per Skript in Blender gebaut (`tools/blender/`, Python mit `pip install bpy`):
```
python tools/blender/build_all.py             # alle Modelle + Vorschaubilder
python tools/blender/build_all.py Carousel    # nur eines
```
Vorschaubilder landen in `tools/blender/out/previews/`. Danach die geänderten Modelle erneut hochladen (`upload_assets.py --only Carousel --force`).

Technik: Der Platzhalter wird weiterhin gebaut (Sitze, Drehpunkte, Kollision, Schilder, Türen), nur unsichtbar. Die Meshes hängen an denselben beweglichen Teilen (`Rotor`, `Horse1…`, `Wheel`, `Gondola1…`, `Cup1…`, `Car…`), deshalb funktionieren alle Animationen unverändert. Drei kleine Marker-Würfel im Modell sorgen dafür, dass Lage, Drehung und Größe nach dem Import exakt stimmen.

## Projektstruktur

```
default.project.json        Rojo-Projekt
src/shared/                 → ReplicatedStorage.Shared (Server + Client)
  Config.lua                Alle Zahlen: Startgeld, Offline-Rate, Robux-IDs …
  Catalog.lua               Baukatalog: Preise, Bauzeiten, Park-Level, Tickets, Menü-Struktur, Kapazität
  Localization.lua          Alle Texte Deutsch/Englisch
  ModelFactory.lua          Platzhalter-Modelle aus Parts (Funktion: Sitze, Drehpunkte, Kollision)
  MeshLibrary.lua           Legt die detaillierten Blender-Modelle über die Platzhalter
  AssetIds.lua              Asset-IDs der hochgeladenen Modelle und Sound-Pakete
  Audio.lua                 Sounds abspielen (3D an Objekten, 2D für den Spieler, Dauergeräusche)
  SoundConfig.lua           Lautstärken, Reichweiten, eigene Sound-IDs
  SoundSheet.lua            (automatisch) wo jeder Sound im Sound-Paket liegt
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
  Controllers/SoundController  Klicks, Münzen, Fanfare, Parkmusik, Menschenmenge, 🔊-Knopf
tools/
  build_rbxlx.py            .rbxlx-Datei bauen
  upload_assets.py          Modelle + Sounds zu Roblox hochladen, IDs eintragen
  blender/                  Blender-Skripte der 3D-Modelle (out/fbx = fertige Modelle, out/previews = Bilder)
  sounds/                   Sound-Paket (samples = CC0-Aufnahmen, out = fertige Pakete)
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

- Ohne hochgeladene Modelle (siehe oben) sieht man die einfachen Platzhalter. Eigene Modelle können eingebaut werden, solange die Namen der beweglichen Teile (`Rotor`, `Horse1…`, `Wheel`, `Gondola1…`, `Car…`, `EntrancePost`) gleich bleiben.
- NPC-Gäste zahlen immer den Standard-Ticketpreis; der einstellbare Preis gilt für echte Besucher.
- Besuchsserver und Teleports funktionieren nur im veröffentlichten Spiel, nicht in Studio.
- Eine Besuchskopie zeigt den letzten gespeicherten Stand des Parks.
