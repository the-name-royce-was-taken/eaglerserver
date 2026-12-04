# Eaglercraft server for Replit

A Replit-ready Eaglercraft WebSocket server using **Velocity + EaglerXServer** in front of a modern **Paper 1.21.4** backend.

## Compatibility goals

- EaglercraftX 1.8 clients
- Eaglercraft 1.12.2 clients
- Eaglercraft 1.5.2 clients when EaglerXRewind is installed/enabled
- Modern Java backend: Paper 1.21.4 (Java 21)

EaglerXServer's own README lists those client families and documents installing its single plugin JAR on Velocity. Older Minecraft protocol support is a separate compatibility layer; some modern 1.21.4 gameplay features cannot be represented on old clients.

## Deploy to Replit

1. Import this GitHub repository into Replit.
2. Use the **Nix** environment from `replit.nix`.
3. In Replit, keep the Run command as `bash start.sh` (already configured in `.replit`).
4. Make sure the Replit web port maps **external 80 -> local 25565**. The listener must be a WebSocket-capable HTTP endpoint.
5. Run the repl and wait for first-time downloads and initial configuration generation.
6. Copy the Replit development domain from the workspace. Connect in Eaglercraft using:
   `wss://YOUR-REPLIT-DEV-DOMAIN/`

Do not append port 25565 to the public WSS URL. Replit terminates HTTPS; EaglerXServer's listener must have TLS disabled behind this proxy.

## What the launcher does

- Downloads Velocity and Paper 1.21.4 into `runtime/` on first run.
- Downloads the latest EaglerXServer, EaglerXRewind, ViaVersion, ViaBackwards, and ViaRewind release JARs into the appropriate plugin folders.
- Generates a Velocity config that binds to `0.0.0.0:25565` and forwards to Paper on `127.0.0.1:25566`.
- Starts Paper first, then Velocity.
- Leaves downloaded server JARs, plugins, worlds, and generated config in the Replit workspace (not committed to Git).

## Important configuration note

EaglerXServer generates its own `plugins/EaglerXServer/` configuration on its first launch. The launcher does not overwrite generated plugin config. After the first run, inspect `runtime/velocity/plugins/EaglerXServer/listeners.toml` (or the generated listeners config filename) and ensure the listener entry injects into `0.0.0.0:25565`, has `velocity_clone_listener = false`, and has TLS disabled. The exact generated filename/schema is controlled by the EaglerXServer release.

EaglerXServer documentation: https://github.com/lax1dude/eaglerxserver

## Security

This project defaults Velocity to offline mode for Eaglercraft compatibility. Offline mode permits username impersonation unless you add a suitable authentication/allowlist system. Do not expose a public server without access controls. Never commit passwords, forwarding secrets, private keys, or player data.

## Replit limitations

A Replit development workspace is not an always-on production game host. The workspace must be running, and Replit's public dev URL/port proxy must permit long-lived WebSocket connections. If the development URL does not proxy WebSocket upgrades to the raw Velocity listener, this hosting mode will not work; use a Replit deployment or a host that supports WebSocket proxying and persistent processes.

## Legal

Minecraft server software and plugin binaries are downloaded at runtime from their respective upstream release sources. This repository does not redistribute those binaries. Review each upstream project's license and terms.
