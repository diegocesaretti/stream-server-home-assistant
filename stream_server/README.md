# Stream Server for Home Assistant

Home Assistant app that runs `perpetus/stream-server` and exposes its Stremio-compatible API on port `11470`.

Use it with the **Stremio Stream Bridge** custom integration.

Home Assistant downloads a prebuilt image for the host architecture: Raspberry Pi 5 uses `aarch64` and PCs use `amd64`. Rust is not compiled on the Home Assistant host.

Playback data is ephemeral. The app stores torrent pieces and temporary server state under `/tmp`, and Stremio Stream Bridge requests cleanup after the player changes to `idle`, `off` or `standby`. Pausing does not clear the buffer.
