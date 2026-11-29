.pragma library
// The OSD timelines (tests/osd/) are their own format, not engine contract rows:
// tst_OSDSystems runs them and uses only EngineRows' differenceOf and messageOf.
// One file of rows per system, by its name, and Cross for rows across systems. A row of a
// system with no folder fails.
// A row: `name`, `systems` (default: the file's name), `options` (the item's
// settings, by system or for the only one), `host` (what's out at the
// start: { card, ring }, each { system, key, at }; once a change comes out
// the simulated host keeps it whole and arbitrates with it),
// `onScreenChanges` and `paused` (for `opens`; default false), `steps`.
// A step: `system` (default: the row's first), `at` (ms; default 3000 after
// the last, past the quiet window), `state` (a step's state laid over that
// system's state, by key: a key given replaces it, null deletes it, one not
// given keeps the very same object, so an event isn't seen anew), `byUser`
// (default false), `settled` (default true; or by key), `tiles` (by key, a
// subset of each one's tile after the step, changed or not), `expect`.
// A system's first step is its first reading: nothing shows. `expect`
// omitted or "none": nothing shows; an object: exactly one change; an
// array: those, in `exposes` order. Each may hold `key` and `show` (checked
// first), any field of the change, `opens`, `action` (a subset of the
// definition's actionOf; null: none), `tile` and `card` (subsets of
// OSDEngine.tileOf and cardOf; card null: none) and `host` (the simulated
// host's decision: a card "open", "replace" or "keep"; a tile "ring",
// "keep", "beside", "suppress" or "retract"; a bar "open", "beside" or
// "suppress"). A subset is EngineRows' compare. The row format is
// docs/dev/features/osd.md › Engine › Timelines.
.import "Audio.js" as Audio
.import "Brightness.js" as Brightness
.import "LockKeys.js" as LockKeys
.import "KeyboardLayout.js" as KeyboardLayout
.import "Privacy.js" as Privacy
.import "Bluetooth.js" as Bluetooth
.import "Wifi.js" as Wifi
.import "Airplane.js" as Airplane
.import "Vpn.js" as Vpn
.import "Battery.js" as Battery
.import "PowerProfile.js" as PowerProfile
.import "Caffeine.js" as Caffeine
.import "Dnd.js" as Dnd
.import "NightLight.js" as NightLight
.import "Recording.js" as Recording
.import "Drives.js" as Drives
.import "Monitors.js" as Monitors
.import "Screenshot.js" as Screenshot
.import "Message.js" as Message
.import "Media.js" as Media
.import "Cross.js" as Cross

var files = {
  "Audio": Audio.rows,
  "Brightness": Brightness.rows,
  "LockKeys": LockKeys.rows,
  "KeyboardLayout": KeyboardLayout.rows,
  "Privacy": Privacy.rows,
  "Bluetooth": Bluetooth.rows,
  "Wifi": Wifi.rows,
  "Airplane": Airplane.rows,
  "Vpn": Vpn.rows,
  "Battery": Battery.rows,
  "PowerProfile": PowerProfile.rows,
  "Caffeine": Caffeine.rows,
  "Dnd": Dnd.rows,
  "NightLight": NightLight.rows,
  "Recording": Recording.rows,
  "Drives": Drives.rows,
  "Monitors": Monitors.rows,
  "Screenshot": Screenshot.rows,
  "Message": Message.rows,
  "Media": Media.rows,
  "Cross": Cross.rows
};
