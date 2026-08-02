# Stream Server for Home Assistant

This app provides a local torrent streaming backend for **Stremio Stream Bridge**. It is based on the MIT-licensed [`perpetus/stream-server`](https://github.com/perpetus/stream-server) project and uses the upstream-supported `libtorrent` backend.

## Installation

1. Add this repository to the Home Assistant app store:
   `https://github.com/diegocesaretti/stream-server-home-assistant`
2. Install **Stream Server for Home Assistant**.
3. Keep TCP ports `11470` and `11471` mapped to the same host ports.
4. Start the app and enable **Start on boot** and **Watchdog**.
5. Open the app logs and confirm that the server is listening on port `11470`.

Version `0.3.0` and later download a prebuilt image from GitHub Container Registry. Home Assistant automatically selects `aarch64` on Raspberry Pi 5 or `amd64` on x86-64 hosts, so the host no longer compiles Rust during installation.

### Migration from the prototype

Version `0.2.0` changed the app slug from `stremio_stream_engine` to `stream_server_home_assistant`. Home Assistant treats the new slug as a separate app. Remove the old prototype before installing the renamed app.

## Connect Stremio Stream Bridge

Open:

**Settings → Devices & services → Stremio Stream Bridge → Configure**

Set **stream-server URL** to:

```text
http://HOME_ASSISTANT_IP:11470
```

Use the real LAN IP of the Raspberry Pi, not `localhost` and not the internal app hostname. Chromecast must be able to open that address directly.

Examples:

```text
http://192.168.1.50:11470
http://homeassistant.local:11470
```

An IP address is usually more reliable for Cast devices.

## Playback cache lifecycle

Version `0.4.0` keeps torrent pieces, temporary indexes and server state under `/tmp`. They are not included in Home Assistant backups and disappear when the app restarts.

Stremio Stream Bridge watches the selected media player. When playback changes to `idle`, `off`, `standby` or `unavailable`, it waits 30 seconds and calls the cleanup API on port `11471`. The app restarts only the stream-server process and recreates an empty temporary workspace. If playback resumes during the delay, cleanup is cancelled. A normal `paused` state keeps the buffer available.

During the first start after updating from an older version, the app removes the former persistent `/data/cache` and `/data/config` directories to recover disk space. `/data/options.json` remains untouched.

## Switching between local and external servers

The integration remains compatible with an external PC server. Change only the configured server URL:

- Local Raspberry Pi server: `http://HOME_ASSISTANT_IP:11470`
- External PC server: `http://PC_IP:11470`

External servers that do not expose the companion cleanup API continue working; the cleanup request is ignored as a non-fatal optional feature.

## Performance

Direct Cast playback does not use the Raspberry Pi GPU. CPU and memory use should stay low after torrent metadata has been resolved. Network and temporary storage throughput are the main resources used.

Real-time transcoding through FFmpeg is available in the upstream server but is not the recommended default on Raspberry Pi. Keep **Audio compatibility** set to `direct` unless a source specifically requires transcoding.

## Troubleshooting

### Integration cannot connect

- Confirm that the app is running.
- Open `http://HOME_ASSISTANT_IP:11470/heartbeat` from another device on the LAN.
- Verify that port `11470` is not used by another service.
- Do not configure the integration with `127.0.0.1`; Cast devices cannot reach that address on Home Assistant.

### Playback cache is not cleared

- Confirm that port `11471` is mapped to `11471`.
- Open `http://HOME_ASSISTANT_IP:11471/health`; it should return `{"ok":true}`.
- Check the app log for `Playback ended; clearing ephemeral stream data`.
- Pausing intentionally does not clear the cache. Stop playback or close the Cast receiver.

### Cast starts but video does not play

Use the integration's source fallback and Cast compatibility filter. Prefer MP4, H.264 and AAC sources. MKV, HEVC, DTS and multichannel audio may still be unsupported by the receiver.

### Image download fails

Confirm that the Home Assistant host has internet access and can reach `ghcr.io`. The app no longer compiles locally; installation depends on downloading the public versioned container image.

## Legal

Use torrent and streaming providers only for media you are authorized to access and reproduce.
