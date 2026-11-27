#!/bin/sh
# WG Media Player smart installer
# -----------------------------------------------------------------------------
# One-liner:
#   wget -qO - https://raw.githubusercontent.com/westy4ever/wgmediaplayer/main/install.sh | sh
#
# Detects the box architecture + Python version, downloads the matching compiled
# .ipk from this public repo, and installs it with opkg. TLS verification is ON.
# -----------------------------------------------------------------------------

# --- where the compiled .ipk live (public repo, raw URLs) --------------------
OWNER="westy4ever"
REPO="wgmediaplayer"
BRANCH="main"
BASE="https://raw.githubusercontent.com/$OWNER/$REPO/$BRANCH"
PKG="enigma2-plugin-extensions-wgmediaplayer"
PLUGDIR="/usr/lib/enigma2/python/Plugins/Extensions/WGMediaPlayer"

say()  { echo "[WG Media Player] $*"; }
die()  { echo "[WG Media Player] ERROR: $*" >&2; exit 1; }

# --- scratch dir -------------------------------------------------------------
TMP=/tmp
[ -d /var/volatile/tmp ] && TMP=/var/volatile/tmp

# --- architecture detection --------------------------------------------------
# 1) enigma.info is the authoritative source on modern OpenATV images.
ARCH=""
if [ -r /usr/lib/enigma.info ]; then
    ARCH=$(sed -n 's/^architecture=//p' /usr/lib/enigma.info | tr -d '"'"'"' \r")
fi
# normalise / validate against what we actually build
case "$ARCH" in
    cortexa15hf-neon-vfpv4|aarch64) : ;;          # built directly
    armv7ahf-neon)  ARCH=cortexa15hf-neon-vfpv4 ;; # same 32-bit family
    *) ARCH="" ;;
esac
# 2) fall back to the opkg architecture list
if [ -z "$ARCH" ] && command -v opkg >/dev/null 2>&1; then
    for a in cortexa15hf-neon-vfpv4 aarch64; do
        if opkg print-architecture 2>/dev/null | awk '{print $2}' | grep -qx "$a"; then
            ARCH=$a; break
        fi
    done
fi
# 3) last resort: uname -m
if [ -z "$ARCH" ]; then
    case "$(uname -m)" in
        aarch64|arm64)        ARCH=aarch64 ;;
        armv7l|armv7*|arm*)   ARCH=cortexa15hf-neon-vfpv4 ;;
    esac
fi
[ -n "$ARCH" ] || die "unsupported architecture ($(uname -m)). Only armv7 (cortexa15hf-neon-vfpv4) and aarch64 are built."
say "architecture : $ARCH"

# --- Python detection --------------------------------------------------------
PYV=""
for p in python3 python; do
    command -v "$p" >/dev/null 2>&1 || continue
    PYV=$("$p" -c 'import sys;print("%d.%d"%sys.version_info[:2])' 2>/dev/null) && [ -n "$PYV" ] && break
done
if [ -z "$PYV" ] && [ -r /usr/lib/enigma.info ]; then
    PYV=$(sed -n 's/^python=//p' /usr/lib/enigma.info | tr -d '"'"'"' \r")
fi
case "$PYV" in
    3.13|3.14) : ;;
    "") die "could not determine the Python version on this box." ;;
    *)  die "unsupported Python ($PYV). Compiled builds exist only for 3.13 and 3.14." ;;
esac
say "python       : $PYV"

# --- downloader (TLS verification ON) ----------------------------------------
# curl is preferred (robust redirects + enforced TLS); busybox wget verifies
# when the box has ca-certificates (OpenATV 8 ships them).
have() { command -v "$1" >/dev/null 2>&1; }
fetch() {  # fetch URL OUTFILE
    if have curl; then
        curl -fL --proto '=https' --tlsv1.2 -o "$2" "$1"
    elif have wget; then
        wget -O "$2" "$1"
    else
        die "neither curl nor wget is available on this box."
    fi
}
fetch_stdout() {
    if have curl; then curl -fsSL --proto '=https' --tlsv1.2 "$1"
    else wget -qO - "$1"; fi
}

# --- optional: show remote version ------------------------------------------
REMOTE_VER=$(fetch_stdout "$BASE/VERSION" 2>/dev/null | tr -d ' \r\n')
[ -n "$REMOTE_VER" ] && say "latest version: $REMOTE_VER"

# --- download the matching .ipk ---------------------------------------------
ASSET="${PKG}_${ARCH}_py${PYV}.ipk"
URL="$BASE/ipk/$ASSET"
FILE="$TMP/$ASSET"

say "downloading  : $ASSET"
fetch "$URL" "$FILE" || die "download failed. If this is a certificate error, run: opkg update && opkg install ca-certificates ; then retry."

# sanity: non-empty and not an HTML / 404 error page
[ -s "$FILE" ] || die "downloaded file is empty."
if head -c 120 "$FILE" | grep -qi '<html\|404: *Not Found'; then
    rm -f "$FILE"
    die "no build published for ${ARCH}/py${PYV} yet (got an error page)."
fi

# --- clean any stale .py/.pyc from a previous source install -----------------
# The compiled build ships .so; leftover .py/.pyc from an older (source) install
# in the same folder can shadow a module. Remove only Python caches and sources,
# never user data (settings live in /etc/enigma2, not here).
if [ -d "$PLUGDIR" ]; then
    say "clearing old python files from $PLUGDIR"
    find "$PLUGDIR" -name '__pycache__' -type d -prune -exec rm -rf {} + 2>/dev/null
    find "$PLUGDIR" -name '*.pyc' -delete 2>/dev/null
    find "$PLUGDIR" -name '*.py' ! -name 'plugin.py' ! -name '__init__.py' -delete 2>/dev/null
fi

# --- install -----------------------------------------------------------------
say "installing..."
opkg install --force-reinstall --force-overwrite "$FILE" || { rm -f "$FILE"; die "opkg install failed."; }
rm -f "$FILE"
sync
say "done. Restart the GUI (or reboot) to load WG Media Player."
