# Menus: editing and submenus

> **Files:** `qml/services/ui/MenuEditor.qml`, `qml/services/ui/MenuManager.qml`, `qml/config/MenusConfig.qml`, `qml/components/views/Layouts/MenuTarget.qml`, `qml/components/views/Layouts/MenuOpening.qml`, `qml/components/views/Layouts/OpenerButtons.qml`, `qml/components/views/Layouts/MenusSection.qml`, `qml/components/methods/MenuSeeds.qml`, `qml/components/content/Submenu/Submenu.qml`, `qml/components/content/Submenu/MenuSubmenu.qml`, `qml/services/ui/GridEditor.qml`
> **Config:** `Menus.items[]` (`placement: "free"`, `offset`, `gridOffset`, `modules[]` with `Submenu` modules' `menu`, `openOnHover`, `openDelay`)
> **Related:** [Layouts editor](../overlay/layouts-editor.md), [Grid canvas](../overlay/grid-canvas.md), [Popouts](../popouts.md), [Config](../config.md)

### Creating a menu from what opens it
- **What it starts as** is `MenuSeeds.seed(purpose, id, name)` (pure, `tst_MenuSeeds`), over the `Menu` schema's defaults (`ConfigManager.withDefaults`):

  | Purpose | Seed |
  |---|---|
  | `edge` (the default: `addMenu()`) | `placement: edge`, `open.onHover: true` |
  | `popout` | `placement: free`, `animation: fade`, `closeButton: true` |
  | `submenu` | `placement: free`, `animation: fade`, `closeButton: true` |
  | `free` | `placement: free`, `animation: fade`, `closeButton: true`, `freeAnchor.at: centre`, `close.onLeave: false`, `close.onOutsideClick: false` (opened by a bind with the pointer elsewhere, it stays until its close button, Escape or its bind closes it, and never holds the keyboard) |
- **Free menus start with a close button and without Close on outside click**: `close.onOutsideClick` holds the keyboard while the menu is open (its `FocusGrab`, [Popouts](../popouts.md) › Decisions), so the windows behind couldn't be typed in. Only the seeds changed: the schema defaults (both off) and existing menus are as they were, and an edge menu's outside click closes it as before.
- **Layouts' New menu** (`MenusSection`) opens a `StyledContextMenu` of the four purposes, then `addMenu(purpose)`.
  - Each adds the menu to the draft, unsaved. `free` (Free, a floating menu) replaced "Opened by a keybind": no keybind is recorded; once saved, a bind is added from its Opening section as for any menu.
- **A Submenu module's New submenu…** (a link under its `menu` field in `EditorInspector`, through `OptionsGroup.fieldAction`): `addSubmenu(moduleIndex)` adds a free menu to the same draft, sets the module's `menu` to it, then selects it and holds it open beside its parent (selecting it clears the parent's undo history, as any change of menu does: the `GridEditor`'s `scopeKey`). Everything stays in one draft, so nothing points at an unsaved menu from another editor.
- **The bar editor's New menu…** (a link under each menu picker in `WidgetInspector`: a widget's `popout.menu`, a Button's click `menu`): `OverlayManager.newMenuFor(zone, index, path)`.
  - It saves a new `popout` menu at once (`addSavedMenu` → `_commitNew`: the saved config plus that one item, through `ConfigManager.commit`). The menu draft takes it as saved (`ConfigDraft.adopt`), so it doesn't show as unsaved and a later save of the draft keeps it once.
  - It sets the field in the bar draft (`BarManager.updateWidgetProperty`, undoable; a nested field as its whole object), then opens the menu in Layouts as `editOpenedBy` does (`followLink`).
  - So the bar draft never points at an unsaved menu.

### The canvas never moves modules on screen
- The canvas's lattice is the menu's (its cells past the lattice along the edge tinted, `latticeSpan`), so it never moves when modules do.
- Edits never move modules on the screen:
  - `GridEditor.shifted` hands `_keepPlace` the shift `normalize` took off and the bounds before the edit;
  - the menu's `offset` follows, so its modules keep their cells;
  - a module dropped left of the others lands where it was dropped.
