#!/usr/bin/env bash
set -euo pipefail

GDRIVE_FILE_ID="1-5Z7MoZcinQJOL1JO-NZsnc6wdosF5Xw"
COD4X_URL="https://cod4x.ovh/uploads/short-url/59kvOM9hBabZjPJRlLX029BcskI.zip"
PROMOD_URL="${PROMOD_URL:-https://promod.github.io/releases/promodlive220_eu.zip}"
CFG_URL="${CFG_URL:-https://raw.githubusercontent.com/xoxod33p/cod4x-linux-server-installer/main/server.cfg}"

DEFAULT_BASE_DIR="$HOME/cod4servers"
CACHE_DIR="$HOME/.cache/cod4x-installer"

FS_GAME="${FS_GAME:-mods/pml220}"
MAX_CLIENTS="${MAX_CLIENTS:-32}"
PUNKBUSTER="${PUNKBUSTER:-1}"
XMODEL_COUNT="${XMODEL_COUNT:-1200}"
RCON_PASS="${RCON_PASS:-cod4host123}"
KEEP_CACHE="${KEEP_CACHE:-0}"

C_GRN="\033[1;32m"; C_YEL="\033[1;33m"; C_RED="\033[1;31m"; C_OFF="\033[0m"
info()  { echo -e "${C_GRN}[+]${C_OFF} $*"; }
warn()  { echo -e "${C_YEL}[!]${C_OFF} $*"; }
fail()  { echo -e "${C_RED}[x]${C_OFF} $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] && warn "Running as root is not recommended."

SUDO=""
[[ $EUID -ne 0 ]] && command -v sudo >/dev/null 2>&1 && SUDO="sudo"

SERVER_NAME="${1:-}"
SERVER_PORT="${2:-}"
BASE_DIR="${3:-$DEFAULT_BASE_DIR}"

ask() {
    local v=""
    if { exec 3</dev/tty; } 2>/dev/null; then
        printf '%s' "$1" >&2
        read -r v <&3 || true
        exec 3<&-
    fi
    echo "${v:-$2}"
}

[[ -z "$SERVER_NAME" ]] && SERVER_NAME="$(ask "Server name (folder name, no spaces) [cod4server1]: " cod4server1)"
[[ -z "$SERVER_PORT" ]] && SERVER_PORT="$(ask "Server UDP port [28960]: " 28960)"

[[ "$SERVER_NAME" =~ ^[A-Za-z0-9_-]+$ ]] || fail "Server name may only contain letters, numbers, _ and -"
[[ "$SERVER_PORT" =~ ^[0-9]+$ ]] || fail "Port must be a number"

SERVER_DIR="${BASE_DIR}/${SERVER_NAME}"
[[ -e "$SERVER_DIR" ]] && fail "Directory $SERVER_DIR already exists. Choose another name."

install_deps() {
    info "Installing dependencies..."
    if command -v apt-get >/dev/null 2>&1; then
        $SUDO dpkg --add-architecture i386
        $SUDO apt-get update -y
        $SUDO apt-get install -y curl unzip screen python3 python3-pip python3-venv
        if ! $SUDO apt-get install -y libc6:i386 libncurses5:i386 libstdc++6:i386; then
            warn "libncurses5:i386 not available. Trying fallbacks..."
            $SUDO apt-get install -y libc6:i386 libstdc++6:i386 libncurses6:i386 || true
            $SUDO apt-get install -y libtinfo5:i386 || $SUDO apt-get install -y libtinfo6:i386 || true
        fi
    elif command -v dnf >/dev/null 2>&1; then
        $SUDO dnf install -y curl unzip screen python3 python3-pip glibc.i686 libstdc++.i686 zlib.i686
    elif command -v pacman >/dev/null 2>&1; then
        $SUDO pacman -Sy --noconfirm curl unzip screen python python-pip lib32-glibc lib32-gcc-libs
    else
        warn "Unknown package manager. Install curl, unzip, screen, python3 and 32-bit libc/libstdc++ manually."
    fi
}
install_deps

GDOWN=""
setup_gdown() {
    local venv="$CACHE_DIR/venv"
    mkdir -p "$CACHE_DIR"
    if [[ ! -x "$venv/bin/gdown" ]]; then
        info "Setting up gdown..."
        python3 -m venv "$venv"
        "$venv/bin/pip" install --quiet --upgrade pip gdown
    fi
    GDOWN="$venv/bin/gdown"
}
setup_gdown

mkdir -p "$CACHE_DIR"
BASE_ZIP="$CACHE_DIR/cod4_base.zip"
COD4X_ZIP="$CACHE_DIR/cod4x_latest.zip"

if [[ -s "$BASE_ZIP" ]] && unzip -tq "$BASE_ZIP" >/dev/null 2>&1; then
    info "Using cached base game zip: $BASE_ZIP"
else
    info "Downloading base game files from Google Drive..."
    rm -f "$BASE_ZIP"
    "$GDOWN" "$GDRIVE_FILE_ID" -O "$BASE_ZIP" || \
    "$GDOWN" "https://drive.google.com/uc?id=${GDRIVE_FILE_ID}" -O "$BASE_ZIP" || \
        fail "Google Drive download failed (quota exceeded or file not shared as 'Anyone with the link')."
    unzip -tq "$BASE_ZIP" >/dev/null 2>&1 || fail "Downloaded base file is not a valid zip."
fi

info "Downloading latest CoD4X Linux files..."
rm -f "$COD4X_ZIP"
curl -fL --retry 3 -o "$COD4X_ZIP" "$COD4X_URL" || fail "CoD4X download failed."
unzip -tq "$COD4X_ZIP" >/dev/null 2>&1 || fail "Downloaded CoD4X file is not a valid zip."

PROMOD_ZIP="$CACHE_DIR/promod.zip"
if [[ -n "$PROMOD_URL" ]]; then
    info "Downloading PromodLive 2.20..."
    rm -f "$PROMOD_ZIP"
    curl -fL --retry 3 -o "$PROMOD_ZIP" "$PROMOD_URL" || fail "Promod download failed."
    unzip -tq "$PROMOD_ZIP" >/dev/null 2>&1 || fail "Downloaded Promod file is not a valid zip."
fi

mkdir -p "$SERVER_DIR"

unzip_progress() {
    local zip="$1" dest="$2" total i=0 pct fill
    total="$(unzip -Z1 "$zip" | wc -l)"
    [[ "$total" -lt 1 ]] && total=1
    unzip -o "$zip" -d "$dest" | while read -r _; do
        i=$((i + 1))
        pct=$((i * 100 / total))
        [[ $pct -gt 100 ]] && pct=100
        fill=$((pct * 40 / 100))
        printf "\r  [%-40s] %3d%%" "$(printf '#%.0s' $(seq 1 "$fill"))" "$pct" >&2
    done
    printf "\r  [%-40s] 100%%\n" "########################################" >&2
}

extract_flat() {
    local zip="$1" dest="$2" tmp
    tmp="$(mktemp -d -p "$CACHE_DIR")"
    unzip_progress "$zip" "$tmp"
    shopt -s dotglob nullglob
    local bin src items
    bin="$(find "$tmp" -type f -name 'cod4x*_dedrun' | head -n1 || true)"
    if [[ -n "$bin" ]]; then
        src="$(dirname "$bin")"
    else
        items=("$tmp"/*)
        if [[ ${#items[@]} -eq 1 && -d "${items[0]}" ]]; then src="${items[0]}"; else src="$tmp"; fi
    fi
    cp -a "$src"/. "$dest"/
    shopt -u dotglob nullglob
    rm -rf "$tmp"
}

info "Extracting base game files into $SERVER_DIR ..."
extract_flat "$BASE_ZIP" "$SERVER_DIR"

info "Extracting latest CoD4X files into $SERVER_DIR ..."
extract_flat "$COD4X_ZIP" "$SERVER_DIR"

if [[ -n "$PROMOD_URL" ]]; then
    info "Extracting PromodLive into $SERVER_DIR ..."
    PM_TMP="$(mktemp -d -p "$CACHE_DIR")"
    unzip_progress "$PROMOD_ZIP" "$PM_TMP"
    PM_SRC="$(find "$PM_TMP" -type d -iname 'pml220' | head -n1 || true)"
    mkdir -p "$SERVER_DIR/mods"
    if [[ -n "$PM_SRC" ]]; then
        mkdir -p "$SERVER_DIR/mods/pml220"
        cp -a "$PM_SRC"/. "$SERVER_DIR/mods/pml220"/
    else
        warn "No pml220 folder found in the Promod zip. Copying everything to mods/pml220."
        mkdir -p "$SERVER_DIR/mods/pml220"
        cp -a "$PM_TMP"/. "$SERVER_DIR/mods/pml220"/
    fi
    rm -rf "$PM_TMP"
fi

BIN="$(cd "$SERVER_DIR" && ls -1 | grep -E '^cod4x.*_dedrun$' | head -n1 || true)"
if [[ -z "$BIN" ]]; then
    BIN="$(cd "$SERVER_DIR" && find . -maxdepth 2 -type f -name 'cod4x*dedrun*' | head -n1 | sed 's|^\./||' || true)"
fi
[[ -z "$BIN" ]] && warn "Could not find the cod4x *_dedrun binary. Edit start.sh manually." && BIN="cod4x18_dedrun"
chmod +x "$SERVER_DIR/$BIN" 2>/dev/null || true
info "Server binary: $BIN"

mkdir -p "$SERVER_DIR/main"

if [[ -n "$FS_GAME" && ! -d "$SERVER_DIR/$FS_GAME" ]]; then
    warn "Mod folder '$FS_GAME' not found in $SERVER_DIR."
fi

if [[ -n "$CFG_URL" ]] && curl -fsL --retry 3 -o "$SERVER_DIR/main/server.cfg.new" "$CFG_URL"; then
    mv -f "$SERVER_DIR/main/server.cfg.new" "$SERVER_DIR/main/server.cfg"
    info "Installed server.cfg from $CFG_URL"
else
    rm -f "$SERVER_DIR/main/server.cfg.new"
    [[ -n "$CFG_URL" ]] && warn "Could not download server.cfg, using the default one."
fi

if [[ ! -f "$SERVER_DIR/main/server.cfg" ]]; then
    info "Creating default main/server.cfg"
    cat > "$SERVER_DIR/main/server.cfg" <<EOF
set sv_hostname "${SERVER_NAME}"
set sv_maxclients "${MAX_CLIENTS}"
set g_gametype "war"
set rcon_password "${RCON_PASS}"
set g_password ""
set sv_privateClients "0"
set sv_privatePassword ""
set sv_punkbuster "${PUNKBUSTER}"
set sv_disableClientConsole "0"
set sv_fps "20"
set sv_floodprotect "4"
set g_motd "Welcome to ${SERVER_NAME}"
set sv_mapRotation "gametype war map mp_crash gametype war map mp_crossfire gametype war map mp_backlot gametype war map mp_strike"
EOF
fi

SESSION="cod4x_${SERVER_NAME}"

cat > "$SERVER_DIR/start.sh" <<EOF
#!/usr/bin/env bash
cd "\$(dirname "\$0")"
if screen -list | grep -q "\.${SESSION}[[:space:]]"; then
    echo "Server '${SERVER_NAME}' is already running. Attach with: screen -r ${SESSION}"
    exit 0
fi
screen -dmS ${SESSION} ./${BIN} \\
    +set net_port ${SERVER_PORT} \\
    +set sv_maxclients ${MAX_CLIENTS} \\
    +set fs_homepath "\$PWD" \\
    +set fs_game "${FS_GAME}" \\
    +set developer 0 \\
    +set fs_basepath "\$PWD" \\
    +set sv_punkbuster ${PUNKBUSTER} \\
    +exec server.cfg \\
    +map_rotate \\
    +set r_xassetnum "xmodel=${XMODEL_COUNT}"
echo "Started '${SERVER_NAME}' on UDP ${SERVER_PORT}. Console: screen -r ${SESSION}  (detach: Ctrl+A then D)"
EOF

cat > "$SERVER_DIR/stop.sh" <<EOF
#!/usr/bin/env bash
screen -S ${SESSION} -X quit && echo "Stopped '${SERVER_NAME}'." || echo "'${SERVER_NAME}' is not running."
EOF

cat > "$SERVER_DIR/update_cod4x.sh" <<EOF
#!/usr/bin/env bash
set -e
cd "\$(dirname "\$0")"
TMP="\$(mktemp -d -p "\$PWD")"
curl -fL --retry 3 -o "\$TMP/cod4x.zip" "${COD4X_URL}"
unzip -q -o "\$TMP/cod4x.zip" -d "\$TMP/x"
shopt -s dotglob nullglob
BINPATH="\$(find "\$TMP/x" -type f -name 'cod4x*_dedrun' | head -n1)"
[[ -n "\$BINPATH" ]] && SRC="\$(dirname "\$BINPATH")" || SRC="\$TMP/x"
cp -a "\$SRC"/. .
chmod +x ${BIN}
rm -rf "\$TMP"
echo "CoD4X updated. Restart the server: ./stop.sh && ./start.sh"
EOF

chmod +x "$SERVER_DIR"/{start,stop,update_cod4x}.sh

if command -v ufw >/dev/null 2>&1 && $SUDO ufw status 2>/dev/null | grep -q "Status: active"; then
    info "Opening UDP ${SERVER_PORT} in ufw..."
    $SUDO ufw allow "${SERVER_PORT}/udp" || true
else
    warn "Remember to open UDP port ${SERVER_PORT} in your firewall."
fi

if [[ "$KEEP_CACHE" != "1" ]]; then
    info "Removing downloaded zip files to free disk space..."
    rm -f "$BASE_ZIP" "$COD4X_ZIP" "$PROMOD_ZIP"
fi

echo
info "Server '${SERVER_NAME}' created at: ${SERVER_DIR}"
echo "    Start   : ${SERVER_DIR}/start.sh"
echo "    Stop    : ${SERVER_DIR}/stop.sh"
echo "    Console : screen -r ${SESSION}"
echo "    Update  : ${SERVER_DIR}/update_cod4x.sh"
echo "    Config  : ${SERVER_DIR}/main/server.cfg"
echo
START_NOW="$(ask "Start the server now? [y/N]: " n)"
[[ "${START_NOW,,}" == "y" ]] && "$SERVER_DIR/start.sh"
exit 0
