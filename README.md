# 🤿 Scuba Dive Watch Face — Garmin Connect IQ

Deep-ocean themed watch face for Garmin dive computers and sport watches.

---

## ⚡ Quickest way to get the .prg on your watch

### Mac / Linux — run build.sh
```bash
chmod +x build.sh && ./build.sh
```
Auto-downloads SDK, generates signing key, compiles, and optionally copies to connected watch.

### Windows — run build.bat
Double-click `build.bat` — same flow, Windows-native.

### No local toolchain? Use GitHub Actions
1. Push this folder to a GitHub repo
2. **Actions → Build Scuba Dive Watch Face → Run workflow**
3. Pick your device → download the `.prg` artifact

---

## 📲 Install the .prg on your watch
1. Connect Garmin via USB
2. Copy `build/ScubaDiveWatchFace.prg` → `GARMIN/Apps/`
3. Eject → **Settings → Watch Face → Scuba Dive Face**

---

## Features
- Depth arc, tank pressure arc, NDL timer, dive timer
- Water temp, max depth, SAC rate, ascent safety bar
- Color-coded alerts: cyan (safe) · amber (caution) · red (danger)
- Supported on 25+ Garmin devices

## Source
`source/ScubaDiveWatchFaceApp.mc` — edit sensor values and color constants at the top of the file.
