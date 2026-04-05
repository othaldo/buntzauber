# Import Folder

Lege neue Lineart-PNGs in diesen Ordner und starte dann:

```bash
dart run tool/import_lineart_folder.dart
```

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
