# CoD4X Server Installer

Installs a CoD4X + PromodLive 2.20 server on Linux with one command.

## Install

```bash
bash <(curl -Ls https://raw.githubusercontent.com/xoxod33p/cod4x-linux-server-installer/main/install_cod4x.sh)
```

With a server name and port:

```bash
bash <(curl -Ls https://raw.githubusercontent.com/xoxod33p/cod4x-linux-server-installer/main/install_cod4x.sh) server1 28960
```

Run it again with a different name and port to create more servers.

## Requirements

- Ubuntu 22.04 or Debian 11/12 (with sudo)
- Several GB of free disk space

## Manage a server

```bash
cd ~/cod4servers/<name>
./start.sh            # start
./stop.sh             # stop
./update_cod4x.sh     # update CoD4X
screen -r cod4x_<name>    # console (detach: Ctrl+A, then D)
```

Config: `~/cod4servers/<name>/main/server.cfg` (downloaded from this repo).

## Options

Set before the command, e.g. `RCON_PASS=mypass MAX_CLIENTS=24 bash <(curl ...)`.

| Variable      | Default       | Description                    |
|---------------|---------------|--------------------------------|
| `FS_GAME`     | `mods/pml220` | Mod folder                     |
| `MAX_CLIENTS` | `32`          | Max players                    |
| `PUNKBUSTER`  | `1`           | `1` on, `0` off                |
| `KEEP_CACHE`  | `0`           | `1` keeps downloaded zips      |
| `CFG_URL`     | this repo     | `server.cfg` download link     |

## Troubleshooting

- **Google Drive download fails:** the file must be shared as "Anyone with the link", and Google limits downloads when the quota is exceeded. Wait and retry.
- **Missing library error:** run `ldd ./cod4x18_dedrun` in the server folder.
- **Server runs without the mod:** check that `mods/pml220` exists.

Remember to open the server's UDP port in your firewall and change the default RCON password.

## Credits

[CoD4X](https://cod4x.ovh) · [Promod](https://promod.github.io)
