# Shipping Nebulon Strike

**Product:** Windows release `.exe` on itch.io. Dev: `./play` / `play.bat`. Export: `./export.sh`.

---

## 0. Export asset loading (fixed 2026-08)

Exported builds **remap** `res://…png` → `.ctex` and `res://…wav` → `.sample`.

| Wrong (broke Windows .exe) | Right |
|----------------------------|--------|
| `FileAccess` + `Image.load_png_from_buffer` on `res://` | `ResourceLoader.load(path)` → `Texture2D` |
| `AudioStreamWAV.load_from_file(res://…)` | `ResourceLoader.load(path)` → `AudioStream` |

**Symptom when wrong:** no sound; menus/portals/enemy bolts use ugly procedural fallbacks; ships still looked OK because `ShipSprites` already fell back to ResourceLoader.

**Music seamless loops:** imported WAVs are often **QOA-compressed** (`compress/mode=2`). After `ResourceLoader`, `stream.data` is compressed bytes — do **not** derive `loop_end` from `data.size()`. Use `int(round(get_length() * mix_rate))` (see `_load_loop_wav` in `Main.gd`). Wrong math cuts the bed ~40% early → hard jump each loop.

---

## 1. Windows download on itch.io

```bash
./export.sh
# → build/windows/NebulonStrike.exe
# (embed_pck=true: one file; console wrapper may also appear as NebulonStrike.console.exe)
```

1. Put the release binary (and any sidecar) in a folder, e.g. `NebulonStrike-1.0/`  
2. Zip → `NebulonStrike-windows.zip`  
3. On [itch.io](https://itch.io): **Create new project** → kind **Downloadable**  
4. Upload the zip, set **Windows** as platform  

Players unzip and double-click — **no Godot install required.** Saves: `%APPDATA%\NebulonStrike\` (`user://`).

---

## 2. Sector backgrounds

Sector themes recolor rails/stars via `NeonBackground.set_sector_theme` (procedural only). Optional full-screen BG plates can land later if we wire them properly.

---

## Related

| Doc | Topic |
|-----|--------|
| `docs/EXPORT.md` | Templates + `./export.sh` |
| `ROADMAP.md` | Remaining work: **art now**, then balance, then architecture, then itch |
