# Export (Windows `.exe` + Linux binary)

**Share plan:** ship a single Windows downloadable on itch.io. Dev play uses `./play` / `play.bat` — no install scripts. `./export.sh` also builds a Linux binary (`build/linux/NebulonStrike.x86_64`) so the game runs natively on Linux.

## Prerequisites

1. **Godot 4.6.3** (same binary as `./play` / `play.bat` — must match template version exactly)
2. **Export templates** for `4.6.3.stable`

### Install templates

#### A) Auto (Linux `./export.sh`)

If templates are missing under `~/.local/share/godot/export_templates/4.6.3.stable/`, `./export.sh` downloads the official `.tpz` (~1.2 GB) and unpacks it.

#### B) Editor UI

1. Open the project in Godot 4.6.3  
2. **Editor → Manage Export Templates…** (not Project → Export)  
3. Download / install for the matching version  

You should see `windows_release_x86_64.exe` and `linux_release.x86_64` under the templates folder.

## Build

```bash
./export.sh              # → build/windows/NebulonStrike.exe + build/linux/NebulonStrike.x86_64
./export.sh windows      # Windows .exe only
./export.sh linux        # Linux binary only
./export.sh --debug      # debug build (keeps +1000 GOLD menu)
```

On Windows:

```bat
export.bat
export.bat --debug
```

Override binary:

```bash
GODOT_PATH=/path/to/Godot_v4.6.3-stable_linux.x86_64 ./export.sh
```

`build/` is gitignored. Zip the exe (and any sidecar next to it) for itch.

## Dev vs release

| Path | What |
|------|------|
| `./play` / `play.bat` | Live project — day-to-day testing |
| `./export.sh` | Standalone Windows `.exe` + Linux binary for sharing |

No multi-user install / Desktop shortcut scripts — just the exported binary.

## Asset loading note

Exported packs remap `png` → `.ctex` and `wav` → `.sample`. Always load with `ResourceLoader` (not raw `FileAccess` PNG buffers or `AudioStreamWAV.load_from_file` on `res://`). See **SHIPPING.md** for loop / QOA details.
