pragma Singleton
import QtQuick
import qs.components.methods

// How a stack of notification toasts moves (ToastStack): the edge its
// toasts slide in from and out to, which way it grows, where each toast
// sits, how one hides and how it leaves. Newest at the stack's start (its
// edge, or its end of the edge), pushing the rest along. A stack is one set
// request, `content.rows` (`{ id, length, depth }` each, newest first;
// `length` along its edge, `depth` across): each member's slot (the area it
// sits in, toastInsetsOf, the first member's place there, toastSlotsOf, the
// rest stacked down the screen from it, slotsIgnoreOutcomes), the stack's
// box (toastBoxOf), each member's footprint (toastFootprintsOf), where it
// hides and how it leaves (toastMotionOf; how far it lies from the edge it
// slides in from, toastSlideDistanceOf) are the placement engine's answer for
// it. `request` keys it reads: `edgeName`, `detached`, `gap`, `spacing`,
// `slideEdge`, `anchor.position`, `content`.
QtObject {
  id: root

  // The edge a stack's toasts slide in from and out to, `{ edgeName }`.
  // `input`: request, box (the stack at rest on the screen), env
  // - the edge `request.slideEdge` asks for wins
  // - attached, its own edge: it grows out of it
  // - detached, the screen edge nearest the box (bars play no part); a tie
  //   goes to its own edge, else to the sides before top and bottom
  function slideEdge(input) {
    const {
      request,
      box,
      env
    } = input;
    if (request.slideEdge)
      return {
        "edgeName": request.slideEdge.edgeName
      };
    if (!request.detached)
      return {
        "edgeName": request.edgeName
      };
    const own = ScreenEdge.fromName(request.edgeName);
    const gaps = root._edgeDistancesOf(box, env.screen.width, env.screen.height);
    const least = Math.min(...gaps);
    const edge = gaps[own] === least ? own : [ScreenEdge.Left, ScreenEdge.Right, ScreenEdge.Top, ScreenEdge.Bottom].find(e => gaps[e] === least);
    return {
      "edgeName": ScreenEdge.name(edge)
    };
  }

  // How far a rect lies from each screen edge, px: [top, bottom, left,
  // right] (ScreenEdge order)
  function _edgeDistancesOf(rect, screenWidth, screenHeight) {
    return [rect.y, screenHeight - (rect.y + rect.height), rect.x, screenWidth - (rect.x + rect.width)];
  }

  // Which way a stack grows, always down or up the screen: `{ direction:
  // "down" | "up", pinned: NaN, rule }`. A top or bottom stack grows away from
  // its edge; a side one along it, away from its nearer end (down from the
  // middle). `input`: request (`edgeName`, `anchor.position` 0-1 along it)
  function stackGrowsAwayFromEdge(input) {
    const {
      request
    } = input;
    const name = request.edgeName;
    const up = name === "bottom" || (name !== "top" && request.anchor.position > 0.5);
    return {
      "direction": up ? "up" : "down",
      "pinned": NaN,
      "rule": "stackGrowsAwayFromEdge"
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
  // reaches past. A set `request.gap` is the gap on every side, else it is
  // the automatic ones. `input`: request, model, gaps (`{ across, start, end }`,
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
        return request.detached ? request.gap ?? gaps.across : 0;
      if (side === ScreenEdge.oppositeName(name))
        return request.gap ?? gaps.across;
      return request.gap ?? (side === startName ? gaps.start : gaps.end);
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

  // A stack's slots, `{ [id]: { x, y, width, height, rule } }`: the first
  // member (`content.rows[0]`, or the one row of a `content { length, depth }`
  // request keyed `request.id`, its rule `ownZoneExcluded`) in the area
  // (toastInsetsOf) at its edge, `request.anchor.position` (0-1) of the room
  // along it, the others stacked from it (slotsIgnoreOutcomes). `input`:
  // request, env, insets, growth
  function toastSlotsOf(input) {
    const {
      request,
      env,
      insets
    } = input;
    const rows = request.content.rows;
    const {
      length,
      depth
    } = rows ? rows[0] : request.content;
    const width = env.screen.width;
    const height = env.screen.height;
    const name = request.edgeName;
    const vertical = name === "left" || name === "right";
    const room = vertical ? height - insets.top - insets.bottom - length : width - insets.left - insets.right - length;
    const along = (vertical ? insets.top : insets.left) + Math.max(0, room) * request.anchor.position;
    const across = {
      "top": insets.top,
      "bottom": height - insets.bottom - depth,
      "left": insets.left,
      "right": width - insets.right - depth
    }[name];
    const first = {
      "x": vertical ? across : along,
      "y": vertical ? along : across,
      "width": vertical ? depth : length,
      "height": vertical ? length : depth
    };
    return rows ? root.slotsIgnoreOutcomes(input, first) : {
      [request.id]: Object.assign(first, {
        "rule": "ownZoneExcluded"
      })
    };
  }

  // The members of a stack stacked from its first slot `first` (`{ x, y,
  // width, height }`), each by its extent down the screen (`length` on a side
  // edge, `depth` on a top or bottom one), `request.spacing` apart detached
  // and 0 attached: down from it when the stack grows down, up from its far
  // end when it grows up; never by what a claim of theirs meets. `input`:
  // request, growth
  function slotsIgnoreOutcomes(input, first) {
    const {
      request,
      growth
    } = input;
    const vertical = request.edgeName === "left" || request.edgeName === "right";
    const members = request.content.rows;
    const extents = members.map(m => vertical ? m.length : m.depth);
    const stack = root.rows(extents, request.detached ? request.spacing : 0);
    const slots = {};
    for (let i = 0; i < members.length; i++) {
      const y = growth.direction === "down" ? first.y + stack.offsets[i] : first.y - (stack.offsets[i] + extents[i] - extents[0]);
      slots[members[i].id] = {
        "x": first.x,
        "y": y,
        "width": vertical ? members[i].depth : members[i].length,
        "height": extents[i],
        "rule": "slotsIgnoreOutcomes"
      };
    }
    return slots;
  }

  // A stack's box, `{ x, y, width, height }`: its slots' union (they share
  // their along-edge start and width; the topmost slot to the lowest start
  // and extent, so one slot is its own box to the px). `input`: slots
  function toastBoxOf(input) {
    const rects = Object.values(input.slots);
    const top = rects.reduce((a, r) => r.y < a.y ? r : a);
    const bottom = rects.reduce((a, r) => r.y >= a.y ? r : a);
    return {
      "x": Math.min(...rects.map(r => r.x)),
      "y": top.y,
      "width": Math.max(...rects.map(r => r.width)),
      "height": bottom.y - top.y + bottom.height
    };
  }

  // What each member of a stack covers, `{ [id]: rects }`: its slot, as
  // SurfaceRects.footprintOf answers a toast's. `input`: slots
  function toastFootprintsOf(input) {
    return Object.keys(input.slots).reduce((all, id) => Object.assign(all, {
        [id]: PopoutGeometry.offset([input.slots[id]], {
          "x": 0,
          "y": 0
        })
      }), {});
  }

  // Each slot with where it hides (`hidden`, a shift: its extent along the
  // slide plus, detached, how far it lies from the edge it slides in from,
  // toastSlideDistanceOf) and how it leaves (`leave`, by its place in the
  // stack, newest first). `input`: request, env, model, slots, slideEdge
  function toastMotionOf(input) {
    const {
      slots,
      slideEdge
    } = input;
    const edge = ScreenEdge.fromName(slideEdge.edgeName);
    const sideways = edge === ScreenEdge.Left || edge === ScreenEdge.Right;
    return Object.keys(slots).reduce((all, id, index) => {
      const slot = slots[id];
      const distance = (sideways ? slot.width : slot.height) + root.toastSlideDistanceOf(Object.assign({}, input, {
        "box": slot
      }));
      return Object.assign(all, {
        [id]: Object.assign({}, slot, {
          "hidden": root.hiddenShift(edge, distance),
          "leave": root.leave(index, edge, slot.height, distance)
        })
      });
    }, {});
  }
}
