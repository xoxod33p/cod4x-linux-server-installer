# CoD4X Server Installer

One-command installer and server creator for **Call of Duty 4: Modern Warfare** dedicated servers running **CoD4X** and **PromodLive 2.20** on Linux.

Each run creates a fully separate server with its own folder, config, port and start/stop scripts, so you can host as many servers as your machine can handle.

## Features

- Installs the 32-bit libraries CoD4X needs (`libc6`, `libncurses5`, `libstdc++6`)
- Downloads the base game files from Google Drive (cached, so extra servers don't re-download)
- Always downloads the latest CoD4X Linux files and extracts them over the base files
- Downloads and installs PromodLive 2.20 into `mods/pml220`
- Generates a default `main/server.cfg`
- Creates `start.sh`, `stop.sh` and `update_cod4x.sh` for every server
- Runs each server in its own `screen` session
- Opens the UDP port in `ufw` if it is active

## Requirements

- Linux with root or `sudo` access
- Debian / Ubuntu recommended (Fedora and Arch are partly supported)
- Ubuntu 22.04 or Debian 11/12 are the safest choices, because newer releases dropped `libncurses5:i386`
- A working internet connection
- The Google Drive base game file shared as **Anyone with the link**

## Quick start

One-line install:

```bash
bash <(curl -Ls https://raw.githubusercontent.com/xoxod33p/cod4x-linux-server-installer/main/install_cod4x.sh)
```

Pass a server name and port directly:

```bash
bash <(curl -Ls https://raw.githubusercontent.com/xoxod33p/cod4x-linux-server-installer/main/install_cod4x.sh) server1 28960
```

Or clone the repository:

```bash
git clone https://github.com/xoxod33p/cod4x-linux-server-installer.git
cd cod4x-linux-server-installer
chmod +x install_cod4x.sh
./install_cod4x.sh
```

The script asks for a server name and port, installs everything, and offers to start the server.

## Usage

```bash
./install_cod4x.sh [name] [port] [base_dir]
```

| Argument   | Default             | Description                          |
|------------|---------------------|--------------------------------------|
| `name`     | `cod4server1`       | Server folder name (letters, numbers, `_`, `-`) |
| `port`     | `28960`             | UDP port the server listens on       |
| `base_dir` | `~/cod4servers`     | Parent folder for all servers        |

Examples:

```bash
./install_cod4x.sh                       # interactive
./install_cod4x.sh server1 28960         # named server on the default port
./install_cod4x.sh server2 28961         # a second server
./install_cod4x.sh pub1 28960 /opt/cod4  # custom base directory
```

## Configuration

Override settings with environment variables when running the script:

| Variable       | Default                                                   | Description                       |
|----------------|-----------------------------------------------------------|-----------------------------------|
| `FS_GAME`      | `mods/pml220`                                             | Mod folder (`""` for no mod)      |
| `MAX_CLIENTS`  | `32`                                                      | Maximum players                   |
| `PUNKBUSTER`   | `1`                                                       | `1` to enable, `0` to disable     |
| `XMODEL_COUNT` | `1200`                                                    | Value for `r_xassetnum "xmodel="` |
| `RCON_PASS`    | `cod4host123`                                             | RCON password (**change this**)   |
| `PROMOD_URL`   | `https://promod.github.io/releases/promodlive220_eu.zip`  | Promod zip (`""` to skip)         |

Example:

```bash
RCON_PASS='MyStr0ngPass' MAX_CLIENTS=24 ./install_cod4x.sh server2 28961
```

Or with the one-liner:

```bash
RCON_PASS='MyStr0ngPass' bash <(curl -Ls https://raw.githubusercontent.com/xoxod33p/cod4x-linux-server-installer/main/install_cod4x.sh) server2 28961
```

## Folder layout

```
~/cod4servers/<name>/
├── cod4x18_dedrun        # CoD4X server binary
├── main/
│   └── server.cfg        # server configuration
├── mods/
│   └── pml220/           # PromodLive 2.20
├── start.sh
├── stop.sh
└── update_cod4x.sh
```

## Managing a server

```bash
cd ~/cod4servers/<name>

./start.sh            # start in a screen session
./stop.sh             # stop the server
./update_cod4x.sh     # download the latest CoD4X files (restart afterwards)

screen -r cod4x_<name>    # open the server console (detach with Ctrl+A, then D)
```

## Launch command

`start.sh` runs the following (paths are set per server):

```bash
./cod4x18_dedrun \
    +set net_port <port> \
    +set sv_maxclients 32 \
    +set fs_homepath "$PWD" \
    +set fs_game "mods/pml220" \
    +set developer 0 \
    +set fs_basepath "$PWD" \
    +set sv_punkbuster 1 \
    +exec server.cfg \
    +map_rotate \
    +set r_xassetnum "xmodel=1200"
```

## Firewall

Open the UDP port of each server. If `ufw` is active the installer does this for you; otherwise:

```bash
sudo ufw allow 28960/udp
```

## Troubleshooting

**Google Drive download fails**
The file must be shared as "Anyone with the link". Google also blocks heavily downloaded files for about 24 hours when the quota is exceeded. Test manually with:

```bash
~/.cache/cod4x-installer/venv/bin/gdown <FILE_ID> -O test.zip
```

**Missing `libncurses.so.5` or `libtinfo.so.5`**
Run `ldd ./cod4x18_dedrun` in the server folder to see which library is missing, and use Ubuntu 22.04 or Debian 11/12 if your release no longer provides it.

**Server falls back to stock CoD4**
Check that `mods/pml220` exists and contains `.iwd` files.

**Binary not found**
The script looks for `cod4x*_dedrun`. If your zip uses a different name, edit the binary name in `start.sh`.

## Security notes

- Change the default `RCON_PASS` before exposing the server to the internet.
- Run the server as a normal user, not root.

## Credits

- [CoD4X](https://cod4x.ovh) for the server software
- [Promod](https://promod.github.io) for PromodLive

## Disclaimer

This project is not affiliated with Activision, Infinity Ward, CoD4X or Promod. You need a legitimately obtained copy of the game files.
