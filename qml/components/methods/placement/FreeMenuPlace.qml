pragma Singleton
import QtQuick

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
  //   anchor          its freeAnchor: { at: centre | cursor | point, x, y
  //                   (point: the box's centre, % of the screen) }
  //   cursor          { x, y } on this screen, or null (unknown)
  //   spot            { x, y }: the box's top-left asked for (spot()),
  //                   or null
  // The first rule that applies places it: spotPlacesIt, openerPlacesIt,
  // cursorCentersIt, pointCentersIt, freeAreaCentersIt.
  function place(input) {
    return root.spotPlacesIt(input) ?? root.openerPlacesIt(input) ?? root.cursorCentersIt(input) ?? root.pointCentersIt(input) ?? root.freeAreaCentersIt(input);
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

  // A point anchor is centred on that point (% of the screen)
  function pointCentersIt(input) {
    if (input.anchor?.at !== "point")
      return null;
    return root._placedAt(input, input.width * (input.anchor.x ?? 50) / 100, input.height * (input.anchor.y ?? 50) / 100, "", "pointCentersIt");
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
