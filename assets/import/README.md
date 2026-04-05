# Import Folder

Lege neue Lineart-PNGs in diesen Ordner und starte dann:

```bash
dart run tool/import_lineart_folder.dart
```

Oder mit der lokalen Import-Oberfläche vom Repo-Root aus:

```bash
dart run tool/import_ui_server.dart
```

Danach im Browser `http://127.0.0.1:8787` öffnen.

Kurzablauf:

1. PNGs in diesen Ordner legen
2. `dart run tool/import_ui_server.dart` starten
3. Im Browser Bilder auswählen und importieren

Der Importer:

- liest alle `*.png` in `assets/import/`
- erzeugt daraus `*_regions.svg` und `*_overlay.png` in `assets/images/`
- trägt die Motive in `assets/data/coloring_pages.json` ein oder aktualisiert sie

Beispiel:

- `assets/import/mein_dino.png`
- wird zu:
  - `assets/images/mein_dino_regions.svg`
  - `assets/images/mein_dino_overlay.png`
  - Galerie-ID: `mein_dino`
  - Titel: `Mein Dino`

Die PNGs bleiben im Import-Ordner liegen, damit du den Import später einfach erneut anstoßen kannst.
