pragma Singleton
import QtQuick
import qs.components.methods

// How a stack of notification toasts moves (ToastStack): the edge its
// toasts slide in from and out to, which way it grows, where
// each toast sits, and how one leaves. Newest at the stack's start (its
// edge, or its end of the edge), pushing the rest along. A toast's slot (the
// area it sits in, toastInsetsOf, and its place there, toastSlotsOf; how far
// it lies from the edge it slides in from, toastSlideDistanceOf) is the
// placement engine's answer for it.
QtObject {
  id: root

  // The ScreenEdge a stack's toasts slide in from and out to. p:
  // { attached, edge (ScreenEdge), rect ({ x, y, width, height }, the
  // stack at rest on the screen), screenWidth, screenHeight, override
  // ("auto" or an edge name) }
  // - an override other than "auto" wins
  // - attached, its own edge: it grows out of it
  // - detached, the screen edge nearest the rect (bars play no part); a
  //   tie goes to its own edge, else to the sides before top and bottom
  function slideEdge(p) {
    const forced = ScreenEdge.fromName(p.override ?? "auto");
    if (forced >= 0)
      return forced;
    if (p.attached)
      return p.edge;
    const r = p.rect;
    const gaps = root._edgeDistancesOf(r, p.screenWidth, p.screenHeight);
    const least = Math.min(...gaps);
    if (gaps[p.edge] === least)
      return p.edge;
    for (const e of [ScreenEdge.Left, ScreenEdge.Right, ScreenEdge.Top, ScreenEdge.Bottom]) {
      if (gaps[e] === least)
        return e;
    }
    return p.edge;
  }

  // How far a rect lies from each screen edge, px: [top, bottom, left,
  // right] (ScreenEdge order)
  function _edgeDistancesOf(rect, screenWidth, screenHeight) {
    return [rect.y, screenHeight - (rect.y + rect.height), rect.x, screenWidth - (rect.x + rect.width)];
  }

  // Which way a stack on `edge` at `position` (0-1 along it) grows, always
  // down or up the screen: { sign: 1 (down) | -1 (up) }. A top or bottom
  // stack grows away from its edge; a side one along it, away from its
  // nearer end (down from the middle)
  function growth(edge, position) {
    if (edge === ScreenEdge.Top)
      return {
        "sign": 1
      };
    if (edge === ScreenEdge.Bottom)
      return {
        "sign": -1
      };
    return {
      "sign": position > 0.5 ? -1 : 1
    };
  }

  // Where each toast sits along the stack, newest (index 0) first:
  // { offsets: [px from the stack's start], length (px, all of them) }
  function rows(heights, spacing) {
    const offsets = [];
    let at = 0;
    for (let i = 0; i < heights.length; i++) {
      offsets.push(at);
      at += heights[i] + (i < heights.length - 1 ? spacing : 0);
    }
    return {
      "offsets": offsets,
      "length": at
    };
  }

  // The shift ({ x, y }) that hides something `distance` px out through
  // `edge`
  function hiddenShift(edge, distance) {
    return [
      {
        "x": 0,
        "y": -distance
      },
      {
        "x": 0,
        "y": distance
      },
      {
        "x": -distance,
        "y": 0
      },
      {
        "x": distance,
        "y": 0
      }
    ][edge];
  }

  // How a toast leaves: { shift ({ x, y }), tuck }. The one at the stack's
  // start (index 0), or any whose slide crosses no other toast (sideways
  // out of the stack), slides all the way out (`distance`,
  // past the clip). One further along a stack sliding the way it grows
  // would pass behind the others: it tucks under them instead (`tuck`,
  // drawn beneath), sliding `size` / 2 toward the edge as it fades.
  function leave(index, slide, size, distance) {
    const along = slide === ScreenEdge.Top || slide === ScreenEdge.Bottom;
    if (index === 0 || !along)
      return {
        "shift": root.hiddenShift(slide, distance),
        "tuck": false
      };
    return {
      "shift": root.hiddenShift(slide, size / 2),
      "tuck": true
    };
  }

  // The area a toast sits in, `{ top, right, bottom, left }` px in from
  // each screen edge: past the bars' and menus' space and the frame line
  // plus the gap there (its own edge's none while attached), past other
  // programs' space and every dock band but on its own edge, which it
  // reaches past. `input`: request, model, gaps (`{ across, start, end }`,
  // the automatic gaps), dockZone
  function toastInsetsOf(input) {
    const {
      request,
      model,
      gaps,
      dockZone
    } = input;
    const name = request.edgeName;
    const [startName] = ScreenEdge.endEdges(name);
    const gapOf = side => {
      if (side === name)
        return request.detached ? gaps.across : 0;
      if (side === ScreenEdge.oppositeName(name))
        return gaps.across;
      return side === startName ? gaps.start : gaps.end;
    };
    const inset = side => {
      const edge = model.edges[side];
      return Math.max(edge.frameLine + gapOf(side), edge.reserved + edge.menuZone) + edge.foreign + (side === name ? 0 : dockZone[side]);
    };
    return {
      "top": inset("top"),
      "right": inset("right"),
      "bottom": inset("bottom"),
      "left": inset("left")
    };
  }

  // How far a toast's slot lies from its window's slide-side edge, px: 0
  // attached, else its distance from the screen edge it slides in from less
  // what other programs reserve there. `input`: request, env, model, box (its
  // slot), slideEdge
  function toastSlideDistanceOf(input) {
    const {
      request,
      env,
      model,
      box,
      slideEdge
    } = input;
    if (!request.detached)
      return 0;
    return root._edgeDistancesOf(box, env.screen.width, env.screen.height)[ScreenEdge.fromName(slideEdge.edgeName)] - model.edges[slideEdge.edgeName].foreign;
  }

  // A toast's slot, `{ [request.id]: { x, y, width, height, rule } }`: its
  // content (`length` along its edge, `depth` across) in the area
  // (toastInsetsOf) at its edge, at the start, centre or end of the room
  // along it by `anchor.kind`, its start for any other kind, as
  // `SurfaceContext.alignedAt`. `input`: request, env, insets
  function toastSlotsOf(input) {
    const {
      request,
      env,
      insets
    } = input;
    const {
      length,
      depth
    } = request.content;
    const width = env.screen.width;
    const height = env.screen.height;
    const name = request.edgeName;
    const vertical = name === "left" || name === "right";
    const room = vertical ? height - insets.top - insets.bottom - length : width - insets.left - insets.right - length;
    const share = request.anchor.kind === "centre" ? 0.5 : Number(request.anchor.kind === "end");
    const along = (vertical ? insets.top : insets.left) + Math.max(0, room) * share;
    const across = {
      "top": insets.top,
      "bottom": height - insets.bottom - depth,
      "left": insets.left,
      "right": width - insets.right - depth
    }[name];
    return {
      [request.id]: {
        "x": vertical ? across : along,
        "y": vertical ? along : across,
        "width": vertical ? depth : length,
        "height": vertical ? length : depth,
        "rule": "ownZoneExcluded"
      }
    };
  }
}
