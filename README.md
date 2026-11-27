# WG Media Player — installer & compiled builds

Public distribution for **WG Media Player**. The plugin source is kept private;
only the compiled, ready-to-install binaries live here.

## Install (on the box)

```
wget -qO - https://raw.githubusercontent.com/westy4ever/wgmediaplayer/main/install.sh | sh
```

The installer auto-detects your receiver's architecture and Python version,
clears any old source files from the plugin folder, downloads the matching
`.ipk`, and installs it with `opkg`. TLS verification is on; if your box reports
a certificate error, run `opkg update && opkg install ca-certificates` once, then
retry. Your settings, favourites and history (in `/etc/enigma2`) are untouched.

After it finishes, restart the GUI (or reboot) to load the plugin.

## Supported targets

| Architecture              | Boxes (examples)                    | Python |
|---------------------------|-------------------------------------|--------|
| `cortexa15hf-neon-vfpv4`  | Vu+ (DUO4K, …), Zgemma, Octagon, …  | 3.13 / 3.14 |
| `aarch64`                 | Dreambox One / Two                  | 3.13 / 3.14 |

The compiled `.ipk` are in [`ipk/`](ipk/). They ship Cython-compiled `.so`
modules — the plugin runs identically to the source build, installed into
`Plugins/Extensions/WGMediaPlayer`.

## Manual install

Download the file matching your box from [`ipk/`](ipk/) and either:

- **WG File Manager** → *Install plugin (to the system)*, or
- terminal: `opkg install --force-reinstall --force-overwrite <file>.ipk`

Current version: see [`VERSION`](VERSION).
