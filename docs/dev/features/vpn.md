# VPN

> **Files:** `backend/internal/nmvpn/`, `backend/internal/daemon/vpn.go`, `qml/services/system/VpnManager.qml`, `qml/components/content/parts/VpnRow.qml`, `qml/components/content/VpnConnections/VpnConnections.qml`, `qml/components/bar/widgets/Vpn/Vpn.qml`, `qml/components/bar/widgets/Network/Network.qml`, `qml/components/content/WifiNetworks/WifiNetworks.qml`, `scripts/dev/vpn_fixtures.sh`, `qml/config/VpnConfig.qml`
> **Config:** `Vpn` (`VpnConfig`), `Apps.networkEditor`; the Network widget's `showVpnLock` / `vpnColor`
> **Related:** [Networking and Bluetooth](networking-bluetooth.md), [Surfaces](../surfaces.md), [Protocol](../backend/protocol.md), [D-Bus](../backend/dbus.md)

NetworkManager's VPNs (WireGuard, OpenVPN and every other plugin), with Tailscale beside them, as one list to switch from the bar, the Wi-Fi menu, an overlay card or the launcher.

### Why the daemon
Quickshell's `Networking` has no VPN or active-connection types (`DeviceType` is `None`/`Wifi`/`Wired`). So `nmvpn` talks to NetworkManager over the system bus instead:
- **State:** `Settings.ListConnections` and `GetSettings` for each profile, keeping types `vpn` and `wireguard`. Profiles are cached until NetworkManager sends `Updated` or `ConnectionRemoved`. The state is joined with `Manager.ActiveConnections` for each VPN's state and its address (`Ip4Config.AddressData`).
- **Event-driven:** the manager's `PropertiesChanged`, Settings' signals, `Connection.Active.StateChanged` and `VPN.Connection.VpnStateChanged` trigger a reload, with signals gathered over `Settle`. Nothing polls. NetworkManager restarting re-registers the agent (`NameOwnerChanged`).
- **Errors:** a connection going down records its reason (`reasonError`: `no-secrets`, `login-failed`, `timeout`, `service-failed`, `failed`), kept until it's tried again. A disconnect someone asked for (reason 2) records none, so `error` on an off VPN means it failed or dropped.
- **Import:** `Import` runs `nmcli connection import type <wireguard|openvpn> file <path>` (by extension, `.conf` / `.ovpn`; an OpenVPN file without the plugin is refused first), through the daemon's command runner: NetworkManager's import is its plugins' own code, which only libnm clients run, so there's no D-Bus call for it.
- **Down:** takes down every active path recorded for the VPN. Paths of earlier connections stay recorded (a failure may still come for them), so picking one alone often hit a dead path, NetworkManager answered `ConnectionNotActive`, and the live tunnel stayed up.
- **Plugins:** a VPN whose plugin has no `.name` file in `/usr/lib/NetworkManager/VPN` or `/etc/NetworkManager/VPN` is `plugin: false` (`error: plugin-missing`), and `Up` refuses it instead of letting NetworkManager fail.

### Protocol
- **Methods:** `vpn.get`, `vpn.up {uuid}`, `vpn.down {uuid}`, `vpn.import {path}`, and `vpn.secret {id, secrets | cancel}` (from the shell only).
- **Pushes:** `vpn.state` (latest wins), `vpn.secretRequest` and `vpn.secretDone`, on the hello topic `vpn`.

### The secret agent
- axiom registers as `org.axiom.shell` with NetworkManager's AgentManager.
- `GetSecrets` for a `vpn` or `wireguard` setting, with interaction allowed, pushes a `SecretRequest`. Its fields come from NetworkManager's hints, else from the setting's `*-flags` (agent-owned or not saved, and required). The answer waits, using `dbus.Method.Defer`, until `vpn.secret` replies.
- Anything else, no interaction, or no shell connected gets `NoSecrets` at once, so NetworkManager goes on to another agent (nm-applet) if there is one.
- `CancelGetSecrets` or NetworkManager leaving ends the request and pushes `vpn.secretDone`.
- Secrets aren't stored: `SaveSecrets` and `DeleteSecrets` do nothing.
- The shell asks in the shared prompt ([Surfaces](../surfaces.md)), wherever the VPN was started from (a row, `/vpn`, the keybind, nmcli, autoconnect): the VPN's name, NetworkManager's message (else "Signing in as {user}"), a field per secret (`fieldLabel`), Connect / Cancel. Connect answers `vpn.secret {id, secrets}`; Cancel, Escape or a click outside `vpn.secret {id, cancel}`, so NetworkManager goes on to nm-applet if it runs. `vpn.secretDone` withdraws it, as does taking the VPN down or a hello (a new daemon). A wrong password is NetworkManager's `login-failed` on the row; it asks again with a new request if it retries.

### Shell
- **VpnManager:**
  - `rows` merges the profiles with a Tailscale row (id `tailscale`, through `TailscaleManager`) while something holds `acquire()` and `VpnConfig.showTailscale` is on. Tailscale is polled; NetworkManager's state isn't. Its row is connecting or disconnecting only while `tailscale up` / `down` runs (`TailscaleManager.pending`), not for its other actions; its error counts only while off, and says `TailscaleManager.lastError` itself (`message`), else needs-login; clicking it while logged out runs `TailscaleManager.logIn()`.
  - Rows stay in name order, so nothing moves under the pointer.
  - `toggle`, `toggleLast` (the VPN used last, kept in `StateManager` as `vpn` with `folded`; also IPC `vpn toggle`, the `vpn` keybind action and `axiom vpn toggle`, with VpnManager in `_services`; with nothing polling Tailscale it acquires itself until Tailscale's state comes, at most 3 s, acts, and releases, so a bind sees Tailscale too; with no VPN at all it says so on the OSD), `statusText` and `kindIcon`.
  - `pickImport()` owns the file picker itself (the popout asking may close while it's open), then `importFile`; `importError` is the last refusal.
  - `checkPublicIp()` asks `VpnConfig.publicIpUrl` for the address the internet sees, only on a click (nothing is sent otherwise; empty hides it). `publicIp` clears when the VPN up changes, and an answer for an earlier VPN is dropped.
  - `vpn.secretRequest` becomes a `PromptManager.request` (`_askSecrets`, by request id in `_secrets`), as above.
  - An on → off change with an error sends a "VPN disconnected" notification (`VpnConfig.notifyOnDrop`).
- **VpnRow:** a `DeviceRow`. Clicking toggles it.
- **Where VPNs show:**
  - The `VpnConnections` popout and card (`DeviceList` of `VpnRow`s; Import, and Edit connections running `Apps.networkEditor`).
  - The `Vpn` bar widget: click toggles the last VPN, hover opens the popout, `hideWhenOff`.
  - The Network widget (`showVpnLock`): a lock on its icon, and the VPN's name in ticker and stacked styles; its Wi-Fi menu's VPN section unless the popout's `showVpn` is off (`popout.properties.showVpn`, the `WifiNetworks` card's own key).
  - The Wi-Fi menu: a VPN section folded to one row (`VpnManager.folded`, remembered): what's up, or "Off · N saved", and a connect / disconnect button for the VPN up or the last used. Unfolded (a click on the row), every VPN and the public IP check. Hidden with no VPNs; its header's Import VPN button calls `pickImport`.
  - The VPN card's `showPublicIp` adds the same public IP check (`PublicIpRow`) under its header; off by default.
  - The Network card's "VPN ·" line (its `showVpn`; `showChart` and `showIp` leave out the graphs and the address, [Surfaces](../surfaces.md)).
  - `/vpn [name]` in the launcher.

### Testing
`scripts/dev/vpn_fixtures.sh up` adds two profiles owned by the user, so no admin rights are needed:
- A WireGuard profile that really comes up: a peer at TEST-NET 192.0.2.1, routing only 10.99.0.0/24.
- An OpenVPN profile that asks for a password each time and then times out. Without `networkmanager-openvpn` it is added as a profile whose plugin is missing.

`down` removes them. The Go side is tested against a fake NetworkManager on `dbustest` (`nmvpn_test.go`).
