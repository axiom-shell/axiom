pragma ComponentBehavior: Bound
import QtQuick

import qs.config
import qs.components.methods
import qs.services.core
import qs.services.ui

// Editing of one grid of modules (each with a `place` { x, y, w, h } in
// quarter cards), shared by the layouts editor's overlay pages and edge
// menus. Not a singleton: OverlayManager and its MenuEditor each own one,
// point `modulesOf` at the live modules array in their draft and run their
// draft's changed() on `edited`.
//
// Also holds the selection, since the editor page is unloaded `keptFor`
// after the overlay closes. Every edit keeps the selection on its module and shifts
// the grid so its top left module sits at 0, 0: a place left of or above
// the grid (negative x or y) makes room there. A grid with an `area` (the
// lock screen's) is bounded instead: places are absolute, inside it, and
// it never shifts. `allModulesOf` (every module that shifts together: a
// custom widget's layers), `maxBounds` (the most the modules may reach
// across and down, wherever they sit) and `guidesOnBounds` (guides judged
// against `boundsOf` rather than the other modules) are an owner's hooks.
// Required module types (`x-required`) are never removed or duplicated.
//
// Drops, moves and resizes are worked out first as a plan (planAdd,
// planMove, planResize), which the canvas shows while dragging and
// applyPlan() makes; a drop or move past an edge menu's own edge is refused
// (`_withinEdge`): a module put onto others pushes them along `pushDir`.
// Several modules selected together (`group`) move as one (planMoveGroup,
// GridPlacement.pushGroup; the drag's `module-move` payload carries the
// group), nudge with the arrows and go with removeSelection.
// Every edit can be undone (undo/redo; the owner calls clearHistory()
// when it reloads the modules).
//
// The canvas never fits the modules: it fits a frame (GridCanvas.fitBox)
// fixed to what the history began with (`startBounds`, `startExtra`), and
// the view follows the grid. `viewShift` sums what edits shifted the grid
// by (it goes with each undo step), so the frame moves with the modules
// and nothing the user didn't touch moves on the canvas. The canvas gets
// it a turn after the edit, with the owner's draft handing back the
// modules (at once on a reload or a tab switch); `viewPan` and
// `viewZoom` are the user's own pan and zoom of it, outside the history
// (placeView). clearHistory() starts all three over.
QtObject {
  id: root

  // Returns the modules array being edited (mutated in place), or null
  property var modulesOf: () => null
  // Where the modules are shown: "overlay", "menu" or "lockscreen"
  // (x-hosts)
  property string host: "overlay"
  // A bounded grid ({ cols, rows }): modules stay inside it where they
  // are put, and the grid never shifts. null: it grows and shifts back
  // to 0, 0 after every edit
  property var area: null
  // Returns every module that shifts with the edited ones: the modules
  // above, and for a custom widget every layer's elements
  property var allModulesOf: () => root._modules()
  // The most the modules may reach ({ cols, rows } grid units across and
  // down), wherever they sit. null: no limit
  property var maxBounds: null
  // Whether guides and centring are judged against `boundsOf` rather than
  // the other modules (a bounded grid's way)
  property bool guidesOnBounds: root.area !== null
  // An edge menu's screen around its grid (GridPlacement.screenBox) and
  // its edge: the screen along the edge is what its modules are centred
  // on (guideFrame), and what a drop or move may not pass (`_withinEdge`).
  // null for a page or a submenu
  property var screenBox: null
  property string edge: ""
  // How many of this grid's units make one of a card's quarters (2 on a
  // doubled lock screen grid): new modules' default sizes scale by it
  property int sizeScale: 1
  // Axes ({ x, y }, each optional) on which a gap before the modules
  // stays rather than being shifted away after an edit, only negative
  // places being shifted back (a whole-edge menu's, along its edge: it
  // starts at the edge's start whatever its modules reach, so the gap is
  // part of where it sits)
  property var hold: ({})
  // Which way modules a drop lands on are pushed ({ x, y }, one of them 1
  // or -1): down on a page, along an edge menu's edge
  property var pushDir: ({
      "x": 0,
      "y": 1
    })
  // What's being edited (a page, a menu): forms are rebuilt when it changes
  property string scopeKey: ""
  // What one undo history covers (defaults to scopeKey)
  property string historyKey: root.scopeKey
  // For a grid of something other than overlay modules (a custom widget's
  // elements): { make(type, place) → a new entry, size(type) → [w, h] },
  // which makes and sizes the entries. null: overlay modules, by their
  // schema
  property var factory: null

  // The box the grid is designed in ({ cols, rows } grid units): the
  // `area`, else how far the modules reach (a custom widget's: its lattice)
  property var boundsOf: () => root.area ?? GridPlacement.bounds(root._modules())

  // Called in every edit, as the grid shifts back to 0, 0: with the shift
  // taken off ({ x, y } grid units, a place left of or above the grid
  // being negative) and how far the modules reached before the edit
  // (GridPlacement.bounds), so an owner can keep them where they were
  property var shifted: (shift, boundsBefore) => {}

  // After every edit: the owner marks its draft changed
  signal edited

  // Index of the selected module, -1 for none (or for a group)
  readonly property int selected: root._selected
  property int _selected: -1
  // Indices of a group of modules selected together (two or more; a box
  // dragged on the canvas, or Shift/Ctrl+click), else []: moved, nudged
  // and removed together
  readonly property var group: root._group
  property var _group: []

  // How the history began: boundsOf() and snapshotExtra() when it was
  // cleared (what the canvas's frame is made from)
  readonly property var startBounds: root._startBounds
  property var _startBounds: ({
      "cols": 0,
      "rows": 0
    })
  readonly property var startExtra: root._startExtra
  property var _startExtra: null
  // What edits shifted the grid by since then ({ x, y } grid units, summed
  // from normalize's): kept in each snapshot. `viewShift` is what the
  // canvas is given: `_viewShift` a turn after the edit, when the owner's
  // draft re-assigns its modules (at once from clearHistory and from an
  // undo that switched the tab)
  readonly property var viewShift: root._shownShift
  property var _shownShift: ({
      "x": 0,
      "y": 0
    })
  property var _viewShift: ({
      "x": 0,
      "y": 0
    })
  // The user's pan ({ x, y } grid units from the frame's centre) and zoom
  // (1 = the fit) of the canvas
  readonly property var viewPan: root._viewPan
  property var _viewPan: ({
      "x": 0,
      "y": 0
    })
  readonly property real viewZoom: root._viewZoom
  property real _viewZoom: 1

  function placeView(pan, zoom) {
    root._viewPan = pan;
    root._viewZoom = zoom;
  }

  // Why these modules can't be saved as is, each prefixed with `name`, on
  // a bounded grid of `area` ({ cols, rows }; this one's when left out)
  function problemsFor(modules, name, area) {
    const out = [];
    const bounds = area ?? root.area;
    // I18n.tr("an overlay page") I18n.tr("a menu") I18n.tr("the lock screen") I18n.tr("the login screen") I18n.tr("the desktop")
    const hostName = I18n.tr(({
        "overlay": "an overlay page",
        "menu": "a menu",
        "lockscreen": "the lock screen",
        "greeter": "the login screen",
        "desktop": "the desktop"
      })[root.host] ?? root.host);
    (modules ?? []).forEach((module, i) => {
      const type = module?.type;
      if (type && !OverlayConfig.allowedIn(type, root.host))
        out.push(I18n.tr("{0}: {1} can't be placed on {2}", name, type, hostName));
      if (!GridPlacement.canPlace(modules.slice(0, i), module?.place, -1))
        out.push(I18n.tr("{0}: {1} overlaps another module", name, type));
      else if (bounds && !GridPlacement.within(module.place, bounds.cols, bounds.rows))
        out.push(I18n.tr("{0}: {1} is outside the grid", name, type));
    });
    OverlayConfig.requiredFor(root.host).forEach(type => {
      if (!(modules ?? []).some(module => module?.type === type))
        out.push(I18n.tr("{0}: needs its {1} module", name, type));
    });
    return out;
  }

  // A new `type` module's [w, h] on this grid
  function defaultSize(type) {
    if (root.factory)
      return root.factory.size(type);
    return OverlayConfig.defaultSize(type).map(n => Math.min(GridPlacement.maxSpan, n * root.sizeScale));
  }

  // The least [w, h] a new `type` module dropped into a gap shrinks to
  function minSize(type) {
    if (root.factory)
      return [1, 1];
    return OverlayConfig.minSize(type).map(n => Math.min(GridPlacement.maxSpan, n * root.sizeScale));
  }

  // -- Selection --

  // A selection the user switched: the typed text in the selected module's form commits first, while it is still selected, so it never lands on the next one (as KeybindEditor.selectBind)
  function select(index) {
    EditsManager.commitTyping();
    root._select(index);
  }

  function clearSelection() {
    root._group = [];
    root._selected = -1;
  }

  // Selects `indices` together: one is a plain selection (the typed text first, as select)
  function selectGroup(indices) {
    EditsManager.commitTyping();
    root._selectGroup(indices);
  }

  // The non-empty part of a new selection is written first, so a switch between one module and a group never reads as nothing selected in between (InspectorHost closes the selection's sheet on that)
  function _select(index) {
    root._selected = index;
    root._group = [];
  }

  // selectGroup's writes, without the commit
  function _selectGroup(indices) {
    const unique = indices.filter((i, n) => indices.indexOf(i) === n && root.module(i));
    if (unique.length > 1) {
      root._group = unique;
      root._selected = -1;
    } else {
      root._select(unique.length === 1 ? unique[0] : -1);
    }
  }

  // Adds module `index` to the selection, or takes it out
  function toggleSelected(index) {
    const current = root._group.length > 0 ? root._group : root._selected >= 0 ? [root._selected] : [];
    root.selectGroup(current.includes(index) ? current.filter(i => i !== index) : current.concat([index]));
  }

  function isSelected(index) {
    return root._selected === index || root._group.includes(index);
  }

  // The selection as indices: the group, the one selected, or []
  function selection() {
    return root._group.length > 0 ? root._group : root._selected >= 0 ? [root._selected] : [];
  }

  function module(index) {
    return root._modules()?.[index] ?? null;
  }

  function selectedModule() {
    return root.module(root.selected);
  }

  // -- Reading --

  function _modules() {
    return root.modulesOf() ?? null;
  }

  // A free w × h spot: in the area, else null; else the grid's first
  // (GridPlacement.firstFree)
  function _freeSpot(modules, w, h) {
    return root.area ? GridPlacement.firstFreeIn(modules, w, h, root.area.cols, root.area.rows) : GridPlacement.firstFree(modules, w, h);
  }

  // Whether module `index` may be removed or duplicated (not a required
  // one)
  function canRemove(index) {
    const type = root.module(index)?.type;
    return !!type && !OverlayConfig.isRequired(type);
  }

  function _place(x, y, w, h) {
    return {
      "x": x,
      "y": y,
      "w": w,
      "h": h
    };
  }

  // The module whose place is exactly `place` (a swap partner), else -1
  function _sameSpot(modules, place, ignore) {
    return (modules ?? []).findIndex((module, i) => i !== ignore && module?.place && module.place.x === place.x && module.place.y === place.y && module.place.w === place.w && module.place.h === place.h);
  }

  // Inside the `area` when there is one: moved in from past its sides
  // (it may still not fit, when bigger than the area)
  function _intoArea(place) {
    if (!root.area)
      return place;
    return root._place(Math.max(0, Math.min(place.x, root.area.cols - place.w)), Math.max(0, Math.min(place.y, root.area.rows - place.h)), place.w, place.h);
  }

  // Whether `places` and the places of the other modules that shift with
  // them (allModulesOf's) reach no more than maxBounds
  function _withinMax(places) {
    if (!root.maxBounds)
      return true;
    const own = root._modules();
    const others = root._placesOf(root.allModulesOf().filter(m => !own.includes(m)));
    return GridPlacement.coverWithin(others.concat(places), root.maxBounds.cols, root.maxBounds.rows);
  }

  // Whether `places` keep off the far side of an edge menu's own `edge`
  // (GridPlacement.withinEdge, against how far the modules reach now): a drop
  // or move past it is refused (a menu always sits against its edge); a
  // resize past it is not, and the canvas's screen follows the real menu
  // across its edge (MenuTarget)
  function _withinEdge(places) {
    return GridPlacement.withinEdge(places, root.edge, GridPlacement.bounds(root._modules()));
  }

  function _placesOf(modules) {
    return (modules ?? []).map(module => module?.place ?? null);
  }

  // A plan for an edit: what dropping, moving or resizing would do,
  // worked out without changing anything, so the canvas can show it
  // before it's made and applyPlan() make it. { kind ("add" | "move" |
  // "resize"), index (the module edited; -1 for a new one), type (a new
  // one's), place (where it lands), places (every module's place after,
  // a new one last; null when invalid), valid, noop (nothing changes) }
  function _plan(kind, index, type, place, places) {
    if (places && (!root._withinMax(places) || (kind !== "resize" && !root._withinEdge(places))))
      places = null;
    return {
      "kind": kind,
      "index": index,
      "type": type,
      "place": place,
      "places": places,
      "valid": places !== null,
      "noop": false
    };
  }

  // `place` taken by the module at `index` (-1: a new one): onto free
  // cells as is, else pushing what it lands on along pushDir
  function _putOrPush(places, index, place) {
    if (GridPlacement.clearOf(places, place, index, root.area)) {
      const out = places.slice();
      out[index < 0 ? out.length : index] = place;
      return out;
    }
    return GridPlacement.push(places, index, place, root.pushDir, root.area);
  }

  // A new `type` module dropped at `place` (its default size, held by its
  // middle unit, as GridPlacement.canvasDropPlace gives it): on a free
  // cell, the most of its default size that fits there (down to its
  // minSize); on a module, at its default size, pushing what it lands on
  function planAdd(type, place) {
    const modules = root._modules();
    if (!modules || !place || !OverlayConfig.allowedIn(type, root.host) || OverlayConfig.isRequired(type))
      return root._plan("add", -1, type, place, null);
    const places = root._placesOf(modules);
    const cell = {
      "x": place.x + Math.floor((place.w - 1) / 2),
      "y": place.y + Math.floor((place.h - 1) / 2)
    };
    const fitted = GridPlacement.fitPlace(places, cell, [place.w, place.h], root.minSize(type), root.area);
    if (fitted)
      return root._plan("add", -1, type, fitted, places.concat([fitted]));
    const at = root._intoArea(place);
    return root._plan("add", -1, type, at, root._putOrPush(places, -1, at));
  }

  // Module `index` moved with its top left to x, y: exactly onto a module
  // of its size they swap, else it pushes what it lands on
  function planMove(index, x, y) {
    const modules = root._modules();
    const module = modules?.[index];
    if (!module?.place)
      return root._plan("move", index, "", null, null);
    const place = root._intoArea(root._place(x, y, module.place.w, module.place.h));
    const places = root._placesOf(modules);
    if (place.x === module.place.x && place.y === module.place.y) {
      const plan = root._plan("move", index, "", place, places);
      plan.noop = true;
      return plan;
    }
    const other = root._sameSpot(modules, place, index);
    if (other >= 0) {
      const out = places.slice();
      out[other] = root._place(module.place.x, module.place.y, module.place.w, module.place.h);
      out[index] = place;
      return root._plan("move", index, "", place, out);
    }
    return root._plan("move", index, "", place, root._putOrPush(places, index, place));
  }

  // Module `index` resized to `place` (GridPlacement.resizeFrom: any side
  // may move), pushing what it grows onto
  function planResize(index, place) {
    const modules = root._modules();
    const module = modules?.[index];
    if (!module?.place || !place || place.w > GridPlacement.maxSpan || place.h > GridPlacement.maxSpan)
      return root._plan("resize", index, "", place, null);
    const places = root._placesOf(modules);
    const was = module.place;
    if (place.x === was.x && place.y === was.y && place.w === was.w && place.h === was.h) {
      const plan = root._plan("resize", index, "", place, places);
      plan.noop = true;
      return plan;
    }
    return root._plan("resize", index, "", place, root._putOrPush(places, index, place));
  }

  // The modules at `indices` moved together by `dx`, `dy` units (kept
  // inside the `area`), pushing what they land on
  function planMoveGroup(indices, dx, dy) {
    const modules = root._modules();
    const members = (indices ?? []).filter(i => modules?.[i]?.place);
    if (members.length === 0)
      return root._plan("group", -1, "", null, null);
    const before = GridPlacement.cover(members.map(i => modules[i].place));
    if (root.area) {
      dx = Math.max(-before.x, Math.min(dx, root.area.cols - before.x - before.w));
      dy = Math.max(-before.y, Math.min(dy, root.area.rows - before.y - before.h));
    }
    const places = root._placesOf(modules);
    const puts = members.map(i => [i, root._place(places[i].x + dx, places[i].y + dy, places[i].w, places[i].h)]);
    const after = root._place(before.x + dx, before.y + dy, before.w, before.h);
    if (dx === 0 && dy === 0) {
      const plan = root._plan("group", -1, "", after, places);
      plan.noop = true;
      plan.members = members;
      return plan;
    }
    let out = places.slice();
    puts.forEach(([i, place]) => out[i] = place);
    const clear = puts.every(([i, place]) => GridPlacement.clearOf(out.map((p, j) => members.includes(j) ? null : p), place, -1, root.area));
    if (!clear)
      out = GridPlacement.pushGroup(places, puts, root.pushDir, root.area);
    const plan = root._plan("group", -1, "", after, out);
    plan.members = members;
    return plan;
  }

  // What the modules at `exclude` are aligned and centred against, among
  // `places` (GridPlacement.guideFrame): the `area`, else the other
  // modules, an edge menu's screen along its edge
  function guideFrame(places, exclude) {
    return GridPlacement.guideFrame(root.guidesOnBounds ? root.boundsOf() : null, places, exclude, root.screenBox, root.edge);
  }

  // The selection centred across (`axis` "x") or down ("y") in its frame
  // (guideFrame), as a plan (planMove / planMoveGroup; noop when it's
  // centred already). Invalid with `offCentre` when it'd sit between
  // units; null with nothing selected or nothing to centre it in
  function planCentre(axis) {
    const members = root.selection();
    const places = root._placesOf(root._modules());
    const box = GridPlacement.cover(members.map(i => places[i] ?? null));
    const frame = root.guideFrame(places, members);
    if (!box || !frame)
      return null;
    const at = GridPlacement.centredIn(box, frame, axis);
    if (at === null) {
      const plan = root._plan(members.length > 1 ? "group" : "move", -1, "", null, null);
      plan.offCentre = true;
      return plan;
    }
    const dx = axis === "x" ? at - box.x : 0;
    const dy = axis === "y" ? at - box.y : 0;
    return members.length > 1 ? root.planMoveGroup(members, dx, dy) : root.planMove(members[0], box.x + dx, box.y + dy);
  }

  function centreSelection(axis) {
    root.applyPlan(root.planCentre(axis));
  }

  // The selection (at least two modules) taking the places `out` (every
  // module's, or null: it can't) as a plan: invalid when one would
  // overlap another or leave the `area`, noop when nothing moves
  function _planArranged(members, out) {
    const places = root._placesOf(root._modules());
    const plan = root._plan("group", -1, "", out ? GridPlacement.cover(members.map(i => out[i])) : null, out && members.every(i => GridPlacement.clearOf(out, out[i], i, root.area)) ? out : null);
    plan.members = members;
    plan.noop = plan.valid && members.every(i => GridPlacement.samePlace(out[i], places[i]));
    return plan;
  }

  // The selection's edges (`side` "start", "center" or "end") brought
  // level on `axis` ("x" | "y"), as a plan (GridPlacement.alignedPlaces).
  // Invalid with `offCentre` when centring would sit between units
  function planAlign(axis, side) {
    const members = root.selection();
    if (members.length < 2)
      return root._plan("group", -1, "", null, null);
    const out = GridPlacement.alignedPlaces(root._placesOf(root._modules()), members, axis, side);
    const plan = root._planArranged(members, out);
    plan.offCentre = out === null;
    return plan;
  }

  function alignSelection(axis, side) {
    root.applyPlan(root.planAlign(axis, side));
  }

  // The selection spaced evenly along `axis` ("x" | "y") as a plan
  // (GridPlacement.distributedPlaces)
  function planDistribute(axis) {
    const members = root.selection();
    if (members.length < 2)
      return root._plan("group", -1, "", null, null);
    return root._planArranged(members, GridPlacement.distributedPlaces(root._placesOf(root._modules()), members, axis));
  }

  function distributeSelection(axis) {
    root.applyPlan(root.planDistribute(axis));
  }

  // Whether module `index` may take the size w × h (top left kept)
  function canResize(index, w, h) {
    const place = root.module(index)?.place;
    return !!place && root.planResize(index, root._place(place.x, place.y, w, h)).valid;
  }

  // -- History --

  // Snapshots of the edited modules (plus the owner's `snapshotExtra()`)
  // before each edit
  readonly property bool canUndo: root._history.canUndo
  readonly property bool canRedo: root._history.canRedo

  // Owner state that edits change besides the modules (an edge menu's
  // offset, which keeps it in place as its grid shifts): taken with
  // every snapshot and put back with it
  property var snapshotExtra: () => null
  property var restoreExtra: extra => {}

  readonly property EditHistory _history: EditHistory {
    snapshot: () => ({
          "modules": root._modules() ?? [],
          "extra": root.snapshotExtra(),
          "viewShift": root._viewShift
        })
    restore: snap => root._restore(snap)
  }

  onHistoryKeyChanged: root.clearHistory()

  function _showShift() {
    root._shownShift = root._viewShift;
  }

  function _restore(snap) {
    const modules = root._modules();
    if (!modules)
      return;
    const key = root.scopeKey;
    modules.splice(0, modules.length, ...Utils.clone(snap.modules));
    root.restoreExtra(snap.extra);
    root._viewShift = snap.viewShift;
    root._group = [];
    // restoreExtra may replace the array behind _modules(): ask again
    if (root._selected >= (root._modules()?.length ?? 0))
      root._selected = -1;
    root.edited();
    // A tab switched by the undo hands the canvas the other layer at once,
    // so its shift goes at once too
    if (root.scopeKey !== key)
      root._showShift();
    else
      Qt.callLater(root._showShift);
  }

  function undo() {
    if (root._modules())
      root._history.undo();
  }

  function redo() {
    if (root._modules())
      root._history.redo();
  }

  // When the edited modules are reloaded (the draft loaded or reset): the
  // canvas starts over on them, its frame, shift, pan and zoom
  function clearHistory() {
    root._history.clear();
    root._startBounds = root.boundsOf();
    root._startExtra = root.snapshotExtra();
    root._viewShift = {
      "x": 0,
      "y": 0
    };
    root._showShift();
    root.placeView({
      "x": 0,
      "y": 0
    }, 1);
  }

  // -- Editing --

  // Runs an edit. `edit` returns the module to select, false for no
  // change, or undefined to keep the selection on its module. Then
  // shifts the grid so nothing sits at a negative place, or past 0, 0
  // (unless it's bounded by an `area`).
  function _edit(edit) {
    const modules = root._modules();
    if (!modules)
      return;
    const snap = root._history.take();
    const before = modules[root.selected] ?? null;
    const groupBefore = root._group.map(i => modules[i]);
    const boundsBefore = GridPlacement.bounds(modules);
    const focus = edit(modules);
    if (focus === false)
      return;
    root._history.push(snap);
    if (!root.area) {
      const shift = GridPlacement.normalize(root.allModulesOf(), root.hold);
      root.shifted(shift, boundsBefore);
      root._viewShift = {
        "x": root._viewShift.x + shift.x,
        "y": root._viewShift.y + shift.y
      };
    }
    // Re-selected as the edit left it, with no commit: the edit may be a form's own commit (a typed Size runs resizeModule), which a commit here would re-enter
    if (groupBefore.length > 0 && focus === undefined) {
      root._selectGroup(groupBefore.map(m => modules.indexOf(m)).filter(i => i >= 0));
    } else {
      const target = focus ?? before;
      root._select(target ? modules.indexOf(target) : -1);
    }
    root.edited();
    Qt.callLater(root._showShift);
  }

  // A new module of `type` at `place`, its id new in the modules
  // `type` may be a library key (CustomWidgetsConfig.splitKey)
  function _newModule(type, place) {
    if (root.factory)
      return root.factory.make(type, place);
    const key = CustomWidgetsConfig.splitKey(type);
    const module = ConfigManager.withDefaults({
      "id": Utils.newId(key.type, root._modules()),
      "type": key.type
    }, "OverlayModule");
    if (key.properties)
      module.properties = Object.assign({}, module.properties, key.properties);
    module.place = place;
    return module;
  }

  // Makes a plan (planAdd, planMove, planResize), if it's still valid for
  // the modules as they are
  function applyPlan(plan) {
    if (!plan || !plan.valid || plan.noop)
      return;
    root._edit(modules => {
      const adding = plan.kind === "add";
      if (plan.places.length !== modules.length + (adding ? 1 : 0))
        return false;
      if (adding)
        modules.push(root._newModule(plan.type, null));
      plan.places.forEach((place, i) => {
        if (place)
          modules[i].place = Object.assign({}, place);
      });
      if (plan.kind === "group")
        return undefined;
      return modules[adding ? modules.length - 1 : plan.index];
    });
  }

  // A new module at its schema defaults: dropped at `place` when given
  // (planAdd), else at its default size in the first free spot (refused
  // when a bounded grid has none, or past maxBounds)
  function addModule(type, place) {
    // The typed text in the selected module's form first: the new module is selected (as select)
    EditsManager.commitTyping();
    if (place) {
      root.applyPlan(root.planAdd(type, place));
      return;
    }
    if (!OverlayConfig.allowedIn(type, root.host) || OverlayConfig.isRequired(type))
      return;
    root._edit(modules => {
      const size = root.defaultSize(type);
      const at = root._freeSpot(modules, size[0], size[1]);
      if (!at || !root._withinMax(root._placesOf(modules).concat([at])))
        return false;
      const module = root._newModule(type, Object.assign({}, at));
      modules.push(module);
      return module;
    });
  }

  function moveModule(index, x, y) {
    root.applyPlan(root.planMove(index, x, y));
  }

  // To `place` ({ x, y, w, h }: a resize may move any side)
  function resizeModule(index, place) {
    root.applyPlan(root.planResize(index, place));
  }

  // The selected module (or group) moved `dx`, `dy` units (the
  // keyboard's arrows)
  function nudge(dx, dy) {
    if (root._group.length > 0) {
      root.applyPlan(root.planMoveGroup(root._group, dx, dy));
      return;
    }
    const place = root.selectedModule()?.place;
    if (place)
      root.moveModule(root.selected, place.x + dx, place.y + dy);
  }

  // The selected module's bottom right moved `dx`, `dy` units
  function grow(dx, dy) {
    const place = root.selectedModule()?.place;
    if (place)
      root.resizeModule(root.selected, GridPlacement.resizeFrom(place, "se", dx, dy));
  }

  // A copy at the same size in the first free spot
  function duplicateModule(index) {
    if (!root.canRemove(index))
      return;
    // The typed text first: the copy is selected and copies it (as select)
    EditsManager.commitTyping();
    root._edit(modules => {
      const module = modules[index];
      const place = root._freeSpot(modules, module.place.w, module.place.h);
      if (!place || !root._withinMax(root._placesOf(modules).concat([place])))
        return false;
      const copy = Utils.clone(module);
      copy.place = place;
      copy.id = Utils.newId(module.type, modules);
      modules.push(copy);
      return copy;
    });
  }

  // Copies of `modules` (from a grid of `scale`) for the modules `into` (a
  // grid of `intoScale` on `host`, bounded by `area` when given), their
  // arrangement kept: at `at` ({ x, y } or null) when there is room, else
  // the first free spot (GridPlacement.pastedPlaces). Types `host` doesn't
  // take (by library key) and required ones are left out; each copy's id
  // is new among `into` and the copies before it. The copies in order,
  // or null when none is left or there is no room. Changes nothing and
  // reads no editor state: any grid's owner may call it.
  function pastedCopies(modules, scale, into, at, host, area, intoScale) {
    const copies = [];
    (modules ?? []).forEach(module => {
      if (!module || !OverlayConfig.allowedIn(CustomWidgetsConfig.libraryKey(module), host) || OverlayConfig.isRequired(module.type))
        return;
      const copy = Utils.clone(module);
      copy.id = Utils.newId(copy.type, (into ?? []).concat(copies));
      copies.push(copy);
    });
    const places = GridPlacement.pastedPlaces(root._placesOf(into), GridPlacement.scaledPlaces(copies.map(c => c.place), scale, intoScale), at, area);
    if (!places)
      return null;
    copies.forEach((copy, i) => copy.place = places[i]);
    return copies;
  }

  // Copies of `modules` (from a grid of `scale`) added to this grid (see
  // pastedCopies), selected: refused when none is left, there is no room
  // or they would reach past maxBounds
  function pasteModules(modules, scale, at) {
    let pasted = [];
    root._edit(items => {
      const made = root.pastedCopies(modules, scale, items, at, root.host, root.area, root.sizeScale);
      if (!made || !root._withinMax(root._placesOf(items).concat(made.map(c => c.place))))
        return false;
      items.push(...made);
      pasted = made;
      return made[0];
    });
    if (pasted.length > 1)
      root.selectGroup(pasted.map(copy => root._modules().indexOf(copy)));
  }

  // The selection copied beside itself: one module by duplicateModule, a
  // group pasted with its arrangement kept
  function duplicateSelection() {
    const members = root.selection();
    if (members.length === 1)
      root.duplicateModule(members[0]);
    else if (members.length > 1)
      root.pasteModules(members.map(i => root.module(i)), root.sizeScale, null);
  }

  // Every module selected (a group, or the one)
  function selectAll() {
    root.selectGroup((root._modules() ?? []).map((m, i) => i));
  }

  // Module `index` replaced by a new `type` module (a type or library key)
  // in the same place: refused for a required module and a type the host
  // doesn't take. Its options aren't carried over.
  function replaceModule(index, type) {
    const place = root.module(index)?.place;
    if (!place || !root.canRemove(index) || !OverlayConfig.allowedIn(type, root.host) || OverlayConfig.isRequired(type))
      return;
    root._edit(modules => {
      const module = root._newModule(type, Object.assign({}, place));
      modules[index] = module;
      return module;
    });
  }

  // Every module selected (the group, or the one) but required ones
  function removeSelection() {
    const doomed = root.selection().filter(i => root.canRemove(i)).sort((a, b) => b - a);
    if (doomed.length === 0)
      return;
    root._edit(modules => {
      doomed.forEach(i => modules.splice(i, 1));
      root._group = [];
      return null;
    });
  }

  function removeModule(index) {
    if (!root.canRemove(index))
      return;
    root._edit(modules => {
      if (!modules[index])
        return false;
      // A removed selection isn't found again, so it clears
      modules.splice(index, 1);
    });
  }

  // Records an undo step before an edit to `field` (a module's property,
  // or an owner's own setting kept in snapshotExtra); more edits to the
  // same field (typing, a stepper) join it
  function recordField(field) {
    root._history.record(field);
  }

  function updateModuleProperty(index, key, value) {
    const module = root.module(index);
    if (!module || JSON.stringify(module.properties?.[key]) === JSON.stringify(value))
      return;
    root.recordField(`${index}:${key}`);
    if (!module.properties)
      module.properties = {};
    module.properties[key] = value;
    root.edited();
  }

  // Sets one of the module's own keys beside its place (its `contentSize`);
  // `@` keeps its undo step apart from a property of the same name
  function updateModuleField(index, key, value) {
    const module = root.module(index);
    if (!module || JSON.stringify(module[key]) === JSON.stringify(value))
      return;
    root.recordField(`${index}:@${key}`);
    module[key] = value;
    root.edited();
  }
}
