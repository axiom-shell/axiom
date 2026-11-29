# OSD

## Purpose
The on-screen displays: levels as bars, the state of the machine as status icons, and cards saying what just happened. Each OSD is a configurable `EdgePopout` showing an ordered list of systems, one per feature (Audio, Privacy, Vpn, …), each a folder of its own; one engine judges every system's changes alike, and the OSD shows whichever changed last.

## Model

### Systems
- A system is a folder of `qml/components/surfaces/osd/systems/`: its keys (`exposes`), what each change shows, and the declarations it says it with. Its `exposes` keys keep the old type names (tiles and bars alike), so `ShellManager.onScreen(kind)` callers are unchanged.
- An OSD's `systems` items are the `OSDSystem` kind (`OSDSystemBase.yaml`, each system's `schema.yaml`); `OSDConfig` reads them.

### The row
- A click on a tile runs the action its system names through `OSDHost.toggle`, which marks the key's `mark` first, so the change it makes keeps the part shown and a VPN taken down there is expected (its icon, not the Disconnected card).
- `OSDParts.rowTypes` says which tiles show, by the OSD's `row`: `notable` the unusual ones, `all` every one not hidden, `changed` none; plus `kept`, always: the one that just changed and every one shown since icons came out (`OSDHost._kept`, gathered by `_keepRow` in every mode, emptied as the icons fold back or the OSD closes). So Caps Lock off, then Num Lock off, shows both, unlit.

### Events
- A system's event (a drive mounted, the battery low, a monitor, a screenshot) reaches the user through `OSDConfig.routeOf(system, key, notify)`, applied by `NotificationManager.announce`, whose caller names the event's system and key. It shows as its card on an OSD that opens it (`OSDEngine.cardRoute`), else as a notification unless its section's `notify` is off, else nothing. A service sets its event only when routed to the OSD. An event routed to the OSD isn't rerouted: it shows nowhere while the OSD is paused (a window rule, an instant action surface), and is filed instead.
- `OSD.cardsToHistory` (default on) also files an event card shown on an OSD in the notification history's Quiet section: `sendNotification`'s `silent`, no toast and no badge count, one entry per key. Device switches, the VPN, Wi-Fi, the charger and capture cards stay transient.

### What opens it
- A change made on screen doesn't open the OSD (unless `OSD.onScreenChanges`): the UI marks it right before it calls the setter (`ShellManager.onScreen(kind)`, mostly through `ActionsManager.run(id, {fromScreen: true})`). A watcher asks `OSDEngine.byUser(def, key, ShellManager.markAge(mark))`; a change that is the mark's updates an open OSD and never opens a shut one (`OSDEngine.opens`), unless it's an alert. The mark is never a service, keys through IPC and automation (idle, schedules) call the setters too, and both must still open it.
- `axiom message` calls the `osd` target's `message` with all four arguments, `""` for a flag not given (IPC functions take no optional arguments): `ShellManager.osdMessage` shows a message card on `OSDConfig.messageOsd`'s OSD. A message is filed in the Quiet section with `cardsToHistory` (a refusal isn't), and is a notification where no OSD picks Messages. `ShellManager.confirm` answers something just done: confirm is never filed (a toast where no OSD picks Messages); `ShellManager.refuse` sends a refusal (`tone: "warning"`). An IPC action that can't run here says why with it, since a bind or hot corner has no button to grey out.

## Invariants
- A card is re-read, never copied: the host keeps the change that brought it out (`OSDHost._cardChange`, kept as the card folds back and the OSD closes) and shows the card bound to the live state, so it says what holds now (the apps left after another stops, a network's name filling in). Its system taken off the OSD's list, the card folds back (`on_SystemsKeyChanged`; not as its host goes, since any change to the types rebuilds every host).
- The host's window never resizes as parts come and go: it is sized from `AttachedSurface.depthFor(maxContentDepth + padding)`, the surface's depth at its largest, never from the surface's depth less the content's. Two bindings a pass apart, as a part eases, wobbled a few pixels a frame, each wobble resizing the layer window (a stutter on a 240 Hz monitor). Each part's depth, its gap and `_lengthNow` are rounded in `_layout` and the window's depth ceil'd, because a fraction left the content a pixel off its outline.
- The hover strip's `triggerLength` is the open parts' full length, not the eased one, so its window resizes once per part, not every frame.
- `qml/shell/OSD.qml` sets `keepLoaded: true` because the systems report their own changes: watchers must exist while closed. The host's own countdown (`timeout`) only runs while nothing is out.
- No file of a system names another because each is loaded by URL, so qs never has to scan the folder as a module (`qml-pitfalls.md` › URL-loaded files). What the files import must be reached from `qml/shell.qml` and the engine folder the host imports (`qs.components.surfaces.osd.engine`), plus the services and helpers. Anything two systems share goes in `surfaces/osd/design/`, imported by the host.

## Decisions
- The card rule behind every system's policies is a card when the icon can't say what changed: something new that needs details (a device's name, a network joined, the apps that started a capture), or an unexpected or partial departure (a VPN dropping by itself, one app of several stopping). An expected departure (a VPN taken down on screen, the last capture stopping, a toggle) is just the icon.

## Engines and patterns
- One engine judges every system alike: the facade is `OSDEngine` (`qml/components/methods/`, with `OSDParts` for the parts), `OSDHost` builds an `OSDSystemHost` per item of an OSD's `systems` and shows what they report, and [the recipe](../recipes/osd-system.md) walks a new system through it. Its copy-from systems are the recipe's (Caffeine, Privacy, Drives). It is no `scripts/engines.json` entry.
- A definition is mostly declarations: the engine does the hard parts (gaps, settling, reloads, focus-follow, owners across keys, the card's memory) from them. Each policy and `model`, `updateFields`, `userWindow` and most declarations may be set on one `exposes` entry, overriding the system's for that key (`OSDEngine.policy(def, key, name)`).
- A change's `members` (a set's change) are the members as the change saw them: the card's memory. A host keeps the change of its card out, so the card still names who came once they're gone (a picker's preview stream stopping under its card: "Stopped sharing the screen").
- Arbitration (`OSDEngine.arbitrate`) takes the change shown, the incoming one and its age, and answers in this order:
  1. Retract: against a card, a change of the same system and key without a card, with the system's `retractsCardWhenOff` and its tile not `on`, is `"retract"`, at any age.
  2. Yields: a card of a system with `yieldsCard` against another system's card is `"keep"`, at any age: the lowest card never covers another.
  3. Past `OSDEngine.quietWindow` no knock-on.
  4. A knock-on, within the window: the incoming system lists the shown one in `knockOnOf`, another system `absorbs`, or (against a card only) the same system's `sameChange`, or a still card of the same key or of another key of the shown one's group. It makes a card `"keep"`, a change without one `"suppress"`, and the ring `"keep"`.
  5. Else a card `"replace"`s, a change without one shows `"beside"`, and a tile takes the ring.
- A host asks a card only against the card out (with none out it opens). A bar is asked against a card out, else it opens. A tile is asked against a card out first (`"suppress"` ends it, `"retract"` folds it back), then against the ring (`"keep"` ends it), else it takes the ring. A key without a tile part (a message) has no ring.

## Testing
- Timelines: `scripts/run_tests.sh OSDSystems`, from [the recipe](../recipes/osd-system.md) › Check it.
- Seeing it live: [testing](testing.md) › Seeing a page or surface.
