pragma Singleton
import QtQuick
import qs.components.methods

// Where a free menu's box goes on its screen (surfaces/menu/FreeMenu),
// and the side its slide comes in from. Pure: the host passes the screen,
// what's kept clear at each edge, the box, what opened it and its anchor.
// Also which spot it takes over its anchor (a drag, a pop-out, the
// session's).
QtObject {
  id: root

  readonly property var _edges: ["top", "bottom", "left", "right"]

  // Its box's top-left on the screen, and the screen edge it slides in
  // from: { x, y, slideFrom, rule } (slideFrom an edge name, rule the one
  // below that placed it). `input`:
  //   width, height   the screen's size
  //   insets          { top, bottom, left, right }: px kept clear from
  //                   each screen edge (what's reserved there, the gap
  //                   windows keep)
  //   box             { width, height }
  //   opener          { x, y, width, height, edge (an edge name) } on this
  //                   screen: a bar widget that opened it as its popout,
  //                   else null
  //   anchor          its freeAnchor: { at: centre | cursor | placed, x, y
  //                   (placed: whole grid cells from centred) }
  //   cursor          { x, y } on this screen, or null (unknown)
  //   spot            { x, y }: the box's top-left asked for (spot()),
  //                   or null
  //   grid            { unit, gap, pad, cols, rows }: the menu's card unit
  //                   and gap on this screen, the box's pad round its
  //                   modules, the modules' reach in grid units, or null
  //                   (no grid: a placed anchor centres on the free area)
  // The first rule that applies places it: spotPlacesIt, openerPlacesIt,
  // cursorCentersIt, gridPlacesIt, freeAreaCentersIt.
  function place(input) {
    return root.spotPlacesIt(input) ?? root.openerPlacesIt(input) ?? root.cursorCentersIt(input) ?? root.gridPlacesIt(input) ?? root.freeAreaCentersIt(input);
  }

  // With a spot it goes there, clamped
  function spotPlacesIt(input) {
    if (!input.spot)
      return null;
    return root._placedAt(input, input.spot.x + input.box.width / 2, input.spot.y + input.box.height / 2, "", "spotPlacesIt");
  }

  // Opened by a widget it sits at that widget: centred on it along its
  // bar's edge, flush with what's kept clear there, and slides from that
  // edge
  function openerPlacesIt(input) {
    const opener = input.opener ?? null;
    if (!opener || !root._edges.includes(opener.edge))
      return null;
    const box = input.box;
    const left = input.insets.left, top = input.insets.top;
    const right = input.width - input.insets.right, bottom = input.height - input.insets.bottom;
    let cx, cy;
    if (opener.edge === "left" || opener.edge === "right") {
      cy = opener.y + opener.height / 2;
      cx = opener.edge === "left" ? left + box.width / 2 : right - box.width / 2;
    } else {
      cx = opener.x + opener.width / 2;
      cy = opener.edge === "top" ? top + box.height / 2 : bottom - box.height / 2;
    }
    return root._placedAt(input, cx, cy, opener.edge, "openerPlacesIt");
  }

  // A cursor anchor with the cursor known is centred on the cursor
  function cursorCentersIt(input) {
    if (input.anchor?.at !== "cursor" || !input.cursor)
      return null;
    return root._placedAt(input, input.cursor.x, input.cursor.y, "", "cursorCentersIt");
  }

  // A placed anchor sits on its grid: x, y whole cells from centred on the
  // menu's lattice over its screen (an edge menu's offset, on two axes),
  // kept on it
  function gridPlacesIt(input) {
    if (input.anchor?.at !== "placed" || !input.grid)
      return null;
    const grid = input.grid;
    const x = GridPlacement.alongStart(root._lattice(input.width, grid), input.anchor.x, grid.cols) - grid.pad;
    const y = GridPlacement.alongStart(root._lattice(input.height, grid), input.anchor.y, grid.rows) - grid.pad;
    return root._placedAt(input, x + input.box.width / 2, y + input.box.height / 2, "", "gridPlacesIt");
  }

  // The cells gridPlacesIt opens the box at for a spot: { x, y, rule }, the
  // nearest whole cells with the box inside the free area (0 on an axis its
  // modules are longer than the lattice on). `input` is place()'s with
  // `grid` and `spot`; its anchor isn't read.
  function placedCellsOf(input) {
    const grid = input.grid, insets = input.insets;
    return {
      "x": root._nearestOffset(input.width, grid, grid.cols, input.spot.x, insets.left, insets.right, input.box.width),
      "y": root._nearestOffset(input.height, grid, grid.rows, input.spot.y, insets.top, insets.bottom, input.box.height),
      "rule": "placedCellsOf"
    };
  }

  // The lattice over a whole screen side `side` px long
  function _lattice(side, grid) {
    return GridPlacement.menuLattice(side, grid.unit, grid.pad, grid.pad, 0, grid.gap);
  }

  // The offset (cells from centred) that starts `units` cells at the one
  // nearest `spot` px, the box (`length` px long) inside `side` less the
  // insets
  function _nearestOffset(side, grid, units, spot, startInset, endInset, length) {
    const lattice = root._lattice(side, grid);
    const lo = Math.ceil((startInset + grid.pad - lattice.origin) / lattice.step);
    const hi = Math.floor((side - endInset - length + grid.pad - lattice.origin) / lattice.step);
    const cell = Math.round((spot + grid.pad - lattice.origin) / lattice.step);
    const range = GridPlacement.offsetRange(lattice, units);
    const inside = lo <= hi ? Math.max(lo, Math.min(cell, hi)) : cell;
    return Math.max(range.min, Math.min(GridPlacement.offsetFor(lattice, inside, units), range.max));
  }

  // Else it's centred on the free area (a cursor anchor before the cursor
  // is known lands here)
  function freeAreaCentersIt(input) {
    const insets = input.insets;
    return root._placedAt(input, (insets.left + input.width - insets.right) / 2, (insets.top + input.height - insets.bottom) / 2, "", "freeAreaCentersIt");
  }

  // Its box centred on (cx, cy), clamped into the free area (its start
  // kept where it doesn't fit), sliding from `slideFrom`, else from the
  // screen edge nearest its centre; `rule` is the rule that asked
  function _placedAt(input, cx, cy, slideFrom, rule) {
    const insets = input.insets;
    const box = input.box;
    const clamp = (v, lo, hi) => hi < lo ? lo : Math.max(lo, Math.min(hi, v));
    const x = Math.round(clamp(cx - box.width / 2, insets.left, input.width - insets.right - box.width));
    const y = Math.round(clamp(cy - box.height / 2, insets.top, input.height - insets.bottom - box.height));
    return {
      "x": x,
      "y": y,
      "slideFrom": slideFrom !== "" ? slideFrom : root.nearestEdge(x + box.width / 2, y + box.height / 2, input.width, input.height),
      "rule": rule
    };
  }

  // The screen edge nearest a point on a `width` × `height` screen, as an
  // edge name (ties: top, bottom, left, right)
  function nearestEdge(x, y, width, height) {
    const distances = [y, height - y, x, width - x];
    let best = 0;
    for (let i = 1; i < distances.length; i++)
      if (distances[i] < distances[best])
        best = i;
    return root._edges[best];
  }

  // The spot its box takes over its anchor (place()'s `spot`): { x, y },
  // its top-left in px on its screen, or null (opener or anchor). `p`:
  //   dragged      where it was dragged to since it opened, or null
  //   popOut       the docked box's spot it popped out at
  //                (MenuManager.poppedOut: { screen, x, y }), or null
  //   fromWidget   opened by a bar widget (its popout, a Button)
  //   session      its session spot (MenuManager.positions:
  //                { screen, x, y, anchor }), or null
  //   screen       its screen's name
  //   anchor       its freeAnchor
  //   draggable    its `draggable`
  // A drag wins, then a pop-out. Opened by a widget it goes to the
  // widget. Else its session spot, while it's draggable, on its screen
  // (dropped once that screen is gone or the menu moved) and its anchor
  // is still the one it was dragged from (a changed freeAnchor drops it).
  function spot(p) {
    if (p.dragged)
      return {
        "x": p.dragged.x,
        "y": p.dragged.y
      };
    if (p.popOut && p.popOut.screen === p.screen)
      return {
        "x": p.popOut.x,
        "y": p.popOut.y
      };
    if (p.fromWidget)
      return null;
    const session = p.session ?? null;
    if (!session || !p.draggable || session.screen !== p.screen || session.anchor !== root.anchorKey(p.anchor))
      return null;
    return {
      "x": session.x,
      "y": session.y
    };
  }

  // A freeAnchor as a session spot keeps it (spot()'s `anchor` check)
  function anchorKey(anchor) {
    return JSON.stringify(anchor ?? null);
  }
}
