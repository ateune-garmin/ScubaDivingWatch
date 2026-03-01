#!/usr/bin/env bash
# ═══════════════════════════════════════════════════════════════════
#  Scuba Dive Watch Face — Auto Build Script
#  Installs Garmin Connect IQ SDK and compiles a ready-to-upload .prg
#
#  Usage:
#    chmod +x build.sh
#    ./build.sh
#
#  Then copy build/ScubaDiveWatchFace.prg → GARMIN/Apps/ on your watch
# ═══════════════════════════════════════════════════════════════════
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SDK_DIR="$HOME/.garmin/connectiq-sdk"
SDK_VERSION="7.4.3"
BUILD_DIR="$SCRIPT_DIR/build"
KEY_FILE="$HOME/.garmin/developer_key.der"
APP_ID="a3d4e5f6-b789-4cde-8f01-234567890abc"

# ─── Colors ───────────────────────────────────────────────────────
CYAN='\033[0;36m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
RED='\033[0;31m'; BOLD='\033[1m'; RESET='\033[0m'

echo ""
echo -e "${CYAN}${BOLD}🤿  Scuba Dive Watch Face — Build System${RESET}"
echo -e "${CYAN}────────────────────────────────────────${RESET}"
echo ""

# ─── Detect OS ────────────────────────────────────────────────────
OS="$(uname -s)"
ARCH="$(uname -m)"
case "$OS" in
  Darwin)
    SDK_PLATFORM="mac"
    ;;
  Linux)
    SDK_PLATFORM="linux"
    ;;
  *)
    echo -e "${RED}❌  Windows detected. Please run build.bat instead.${RESET}"
    exit 1
    ;;
esac

# ─── Check Java ───────────────────────────────────────────────────
echo -e "${BOLD}[1/5] Checking Java...${RESET}"
if ! java -version 2>&1 | grep -q "version \"1[7-9]\|version \"[2-9][0-9]"; then
  if ! java -version &>/dev/null; then
    echo -e "${YELLOW}  ⚠  Java not found. Installing via package manager...${RESET}"
    if [ "$OS" = "Darwin" ]; then
      if command -v brew &>/dev/null; then
        brew install --cask temurin
      else
        echo -e "${RED}  ❌  Please install Java 17+: https://adoptium.net/${RESET}"
        exit 1
      fi
    else
      sudo apt-get install -y openjdk-21-jdk 2>/dev/null || \
      sudo yum install -y java-21-openjdk 2>/dev/null || {
        echo -e "${RED}  ❌  Please install Java 17+: https://adoptium.net/${RESET}"
        exit 1
      }
    fi
  fi
fi
JAVA_VER=$(java -version 2>&1 | head -1)
echo -e "  ${GREEN}✓  ${JAVA_VER}${RESET}"

# ─── Download Connect IQ SDK ──────────────────────────────────────
echo ""
echo -e "${BOLD}[2/5] Checking Connect IQ SDK...${RESET}"

MONKEYC="$SDK_DIR/bin/monkeyc"

if [ ! -f "$MONKEYC" ]; then
  echo -e "  Downloading Connect IQ SDK ${SDK_VERSION} for ${SDK_PLATFORM}..."
  mkdir -p "$SDK_DIR"

  # Garmin SDK download URL pattern
  SDK_URL="https://developer.garmin.com/downloads/connect-iq/sdks/connectiq-sdk-${SDK_PLATFORM}-${SDK_VERSION}-${SDK_VERSION}.zip"
  FALLBACK_URL="https://developer.garmin.com/downloads/connect-iq/sdks/connectiq-sdk-${SDK_PLATFORM}-${SDK_VERSION}.zip"

  mkdir -p /tmp/garmin-sdk
  if curl -L --progress-bar -o /tmp/garmin-sdk/sdk.zip "$SDK_URL" 2>/dev/null || \
     curl -L --progress-bar -o /tmp/garmin-sdk/sdk.zip "$FALLBACK_URL" 2>/dev/null; then
    echo -e "  Extracting SDK..."
    unzip -q /tmp/garmin-sdk/sdk.zip -d "$SDK_DIR" 2>/dev/null || true
    # SDK often extracts to a subdirectory — flatten it
    INNER=$(find "$SDK_DIR" -name "monkeyc" -type f 2>/dev/null | head -1)
    if [ -z "$INNER" ]; then
      SUBDIR=$(ls "$SDK_DIR" | head -1)
      if [ -d "$SDK_DIR/$SUBDIR/bin" ]; then
        mv "$SDK_DIR/$SUBDIR"/* "$SDK_DIR/" 2>/dev/null || true
      fi
    fi
    rm -rf /tmp/garmin-sdk
  else
    echo ""
    echo -e "${YELLOW}  ⚠  Could not auto-download SDK. Please download manually:${RESET}"
    echo -e "  1. Go to: ${BOLD}https://developer.garmin.com/connect-iq/sdk/${RESET}"
    echo -e "  2. Download the SDK for your OS"
    echo -e "  3. Extract to: ${BOLD}$SDK_DIR${RESET}"
    echo -e "  4. Re-run this script"
    exit 1
  fi
fi

chmod +x "$SDK_DIR/bin/monkeyc" 2>/dev/null || true
echo -e "  ${GREEN}✓  SDK ready at $SDK_DIR${RESET}"

# ─── Developer key ────────────────────────────────────────────────
echo ""
echo -e "${BOLD}[3/5] Checking developer key...${RESET}"

if [ ! -f "$KEY_FILE" ]; then
  echo -e "  Generating developer key (one-time setup)..."
  mkdir -p "$(dirname "$KEY_FILE")"
  openssl genrsa -out "$HOME/.garmin/developer_key.pem" 4096 2>/dev/null
  openssl pkcs8 -topk8 -inform PEM -outform DER -in "$HOME/.garmin/developer_key.pem" \
    -out "$KEY_FILE" -nocrypt 2>/dev/null
  echo -e "  ${GREEN}✓  Key generated at $KEY_FILE${RESET}"
else
  echo -e "  ${GREEN}✓  Key found at $KEY_FILE${RESET}"
fi

# ─── Select target device ─────────────────────────────────────────
echo ""
echo -e "${BOLD}[4/5] Select target device:${RESET}"
echo ""

devices=(
  "descentmk3"       "Garmin Descent Mk3"
  "descentmk3i"      "Garmin Descent Mk3i"
  "descentmk2"       "Garmin Descent Mk2"
  "descentmk2i"      "Garmin Descent Mk2i"
  "descentg2"        "Garmin Descent G2"
  "fenix7"           "Garmin Fenix 7"
  "fenix7pro"        "Garmin Fenix 7 Pro"
  "fenix843mm"       "Garmin Fenix 8 43mm"
  "fenix847mm"       "Garmin Fenix 8 47mm"
  "epix2"            "Garmin Epix 2"
  "epix2pro47mm"     "Garmin Epix 2 Pro 47mm"
  "fr965"            "Garmin Forerunner 965"
  "fr265"            "Garmin Forerunner 265"
  "marq2"            "Garmin MARQ 2"
)

PS3="  Enter number: "
select_options=()
for ((i=0; i<${#devices[@]}; i+=2)); do
  select_options+=("${devices[i+1]}")
done

select opt in "${select_options[@]}"; do
  if [ -n "$opt" ]; then
    idx=$(( (REPLY-1)*2 ))
    TARGET_DEVICE="${devices[$idx]}"
    echo -e "  ${GREEN}✓  Building for: $opt ($TARGET_DEVICE)${RESET}"
    break
  fi
done

# ─── Compile ──────────────────────────────────────────────────────
echo ""
echo -e "${BOLD}[5/5] Compiling...${RESET}"

mkdir -p "$BUILD_DIR"

"$SDK_DIR/bin/monkeyc" \
  -f "$SCRIPT_DIR/monkey.jungle" \
  -o "$BUILD_DIR/ScubaDiveWatchFace.prg" \
  -y "$KEY_FILE" \
  -d "$TARGET_DEVICE" \
  -r \
  --warn

echo ""
echo -e "${GREEN}${BOLD}══════════════════════════════════════════════${RESET}"
echo -e "${GREEN}${BOLD}  ✅  BUILD SUCCESSFUL!${RESET}"
echo -e "${GREEN}${BOLD}══════════════════════════════════════════════${RESET}"
echo ""
echo -e "  Output: ${BOLD}$BUILD_DIR/ScubaDiveWatchFace.prg${RESET}"
echo ""
echo -e "${CYAN}${BOLD}📲  How to install on your Garmin watch:${RESET}"
echo -e ""
echo -e "  1. Connect your Garmin watch via USB"
echo -e "  2. Open the watch storage drive"
echo -e "  3. Copy ${BOLD}ScubaDiveWatchFace.prg${RESET} → ${BOLD}GARMIN/Apps/${RESET}"
echo -e "  4. Eject and disconnect"
echo -e "  5. On watch: ${BOLD}Settings → Watch Face → Scuba Dive Face${RESET}"
echo ""

# Offer to copy automatically if watch is mounted
if [ "$OS" = "Darwin" ]; then
  WATCH_PATH=$(find /Volumes -name "GARMIN" -maxdepth 3 2>/dev/null | head -1)
elif [ "$OS" = "Linux" ]; then
  WATCH_PATH=$(find /media /mnt -name "GARMIN" -maxdepth 4 2>/dev/null | head -1)
fi

if [ -n "$WATCH_PATH" ] && [ -d "$WATCH_PATH/Apps" ]; then
  echo -e "${YELLOW}  🔌  Garmin watch detected at: $WATCH_PATH${RESET}"
  read -p "  Copy PRG to watch now? [y/N]: " COPY_NOW
  if [[ "$COPY_NOW" =~ ^[Yy]$ ]]; then
    cp "$BUILD_DIR/ScubaDiveWatchFace.prg" "$WATCH_PATH/Apps/"
    echo -e "  ${GREEN}✓  Copied! Safely eject your watch and change the watch face.${RESET}"
  fi
fi

echo ""
