pragma Singleton
import QtQuick
import qs.components.methods
import qs.components.methods.chrome

// A submenu on its parent's side (pure): PlacementEngine.solve's stage file for
// a `submenu` request (a child of its parent's answer), as FreeMenuPlace is
// for a free menu. The child opens left or right of its parent's box
// (`sideByRoom`), level with its item (`place`), joined to the stroke its
// parent grows from where an end meets it (`joinOf`), and asks of the parent's
// box the stretch that carries it (`parentStretchOf`); `submenuStagesOf` fills
// the record `surfaceRestOf` shares. All in screen px, from
// `request.parent` (`{ box, edgeName, ends, attach, side }`, the parent's
// answer). Names no SurfaceContext or SurfaceRest member: they name it.
QtObject {
  id: root

  // The side a submenu opens on: its parent's own where that is a submenu's
  // (menus cascade one way), else left where its parent's box centre lies past
  // 0.55 of the screen's room across (inside what bars and menu zones
  // reserve), else right; the other side when its box on that one runs past
  // that room and on the other does not. `input`: request, parent, spans,
  // sideParams
  function sideByRoom(input) {
    const parent = input.parent;
    if (!parent)
      return "right";
    const x = input.spans.x;
    const centre = parent.box.x + parent.box.width / 2;
    const preferred = parent.side ?? (centre > x.start + 0.55 * (x.end - x.start) ? "left" : "right");
    if (!input.request.content)
      return preferred;
    const past = side => {
      const box = root._sideBoxOf(input, side);
      return side === "right" ? box.x + box.width > x.end : box.x < x.start;
    };
    const other = preferred === "left" ? "right" : "left";
    return past(preferred) && !past(other) ? other : preferred;
  }

  // A submenu's parent as a side-edge parent: a submenu parent stands on the
  // side it grows from (its `side`'s opposite) as a box on a left or right edge
  // does, so one path serves both; any other parent unchanged
  function _sideEdgeParentOf(parent) {
    if (!parent?.side)
      return parent;
    return Object.assign({}, parent, {
      "edgeName": ScreenEdge.oppositeName(parent.side)
    });
  }

  // A submenu's stages up to its box, on the record `input` (request, model,
  // env): `parent`, `spans` (the room inside what's reserved at each edge,
  // `{ x, y }` of `{ start, end }`), `sideParams` (what its ends meet on the
  // parent's side), `side`, `request` (its edge the side's opposite), `attach`,
  // `room`, `box`, `join`, `ends`, `parentStretch`, `boxRule`. `request.anchor`
  // is a `start` one: `at` is where its box would start, level with its item.
  // Without a parent or content nothing is placed: the preferred side, free ends.
  function submenuStagesOf(input) {
    const parent = root._sideEdgeParentOf(input.request.parent ?? null);
    const screen = input.env.screen;
    const room = name => input.model.edges[name].reserved + input.model.edges[name].menuZone;
    input.parent = parent;
    input.spans = {
      "x": {
        "start": room("left"),
        "end": screen.width - room("right")
      },
      "y": {
        "start": room("top"),
        "end": screen.height - room("bottom")
      }
    };
    input.attach = {
      "barId": parent?.attach.barId ?? "",
      "detached": false,
      "edgeAway": false,
      "pills": [],
      "pillId": "",
      "rule": "sideByRoom"
    };
    if (parent)
      input.sideParams = root._sideParamsOf(input);
    input.side = root.sideByRoom(input);
    input.request = Object.assign({}, input.request, {
      "edgeName": ScreenEdge.oppositeName(input.side)
    });
    let beside = 0;
    if (parent) {
      const preferred = root.sideByRoom(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "content": null
        })
      }));
      beside = preferred === "right" ? input.spans.x.end - parent.box.x - parent.box.width : parent.box.x - input.spans.x.start;
    }
    input.room = {
      "along": input.spans.y.end - input.spans.y.start,
      "across": beside,
      "rule": "roomIgnoresContent"
    };
    input.box = null;
    if (parent && input.request.content) {
      const placed = root._sideBoxOf(input, input.side);
      input.box = Object.assign({}, placed);
      for (const key of ["mode", "pill", "stretch", "grow"])
        delete input.box[key];
      input.boxRule = "sideByRoom";
      input.join = root._parentJoinOf(input);
      input.parentStretch = root.parentStretchOf(input, placed);
    }
    input.ends = root._submenuEndsOf(input, input.box);
  }

  // What a submenu's ends meet on its parent's side, `place`'s inputs from it
  // (`sideParams`: `{ joinTop, joinBottom, freeTop, freeBottom, growsUp,
  // joinLine }`): an end joins the bar side of a top or
  // bottom parent that isn't detached, runs flush to the free ends, a longer
  // box hangs up past a bottom parent's side or, beside a side edge's, toward
  // the screen's middle; `joinLine` is where a joined end sits. `input`:
  // request, model, env, parent, spans
  function _sideParamsOf(input) {
    const parent = input.parent;
    const edge = ScreenEdge.fromName(parent.edgeName);
    const vertical = edge === ScreenEdge.Left || edge === ScreenEdge.Right;
    const joins = !vertical && !parent.attach.detached;
    // Where a joined end sits, the parent's attach line: its rect's near side
    // less its lead (the rect with no shift by other programs, as a submenu's
    // request takes none); unread where nothing joins
    let joinLine = 0;
    if (joins) {
      const lead = SurfaceRects.surfaceRectOf(Object.assign({}, input, {
        "request": Object.assign({}, input.request, {
          "edgeName": parent.edgeName,
          "content": {
            "length": 0,
            "depth": parent.box.far - parent.box.near
          }
        }),
        "ends": parent.ends,
        "box": parent.box
      })).near - parent.box.attachAt;
      joinLine = edge === ScreenEdge.Bottom ? parent.box.y + parent.box.height + lead : parent.box.y - lead;
    }
    return {
      "joinTop": joins && edge === ScreenEdge.Top,
      "joinBottom": joins && edge === ScreenEdge.Bottom,
      "freeTop": vertical ? !parent.box.startJoined : edge === ScreenEdge.Bottom || !joins,
      "freeBottom": vertical ? !parent.box.endJoined : edge === ScreenEdge.Top || !joins,
      "growsUp": vertical ? parent.box.y + parent.box.height / 2 > (input.spans.y.start + input.spans.y.end) / 2 : edge === ScreenEdge.Bottom,
      "joinLine": joinLine
    };
  }

  // The box on `side` of its parent (its keys: `place`'s answer with
  // `attachAt` from its grow edge to the parent's side less a stroke, its rect
  // and `mode`, `pill`, `stretch`, `grow` as `place` gave them). `input`: request,
  // env, parent, spans, sideParams
  function _sideBoxOf(input, side) {
    const env = input.env;
    const parent = input.parent;
    const facts = input.sideParams;
    const placed = root.place({
      "attach": {
        "start": parent.box.y,
        "length": parent.box.height
      },
      "wanted": input.request.anchor.at,
      "length": input.request.content.length,
      "joinTop": facts.joinTop,
      "joinBottom": facts.joinBottom,
      "joinLine": facts.joinLine,
      "freeTop": facts.freeTop,
      "freeBottom": facts.freeBottom,
      "growsUp": facts.growsUp,
      "screenFrom": input.spans.y.start,
      "screenTo": input.spans.y.end,
      "gap": env.connectorGap,
      "stroke": env.strokeWidth,
      "radius": env.radius
    });
    const toRight = side === "right";
    const box = Object.assign({}, placed, {
      "attachAt": toRight ? parent.box.x + parent.box.width - env.strokeWidth : env.screen.width - parent.box.x - env.strokeWidth,
      "backfill": 1,
      "detached": false,
      "straight": false
    });
    // Its ends' fillets set only where it is free, which is the radius
    const end = {
      "fillet": env.radius
    };
    return Object.assign(box, SurfaceRects.surfaceRectOf(Object.assign({}, input, {
      "request": Object.assign({}, input.request, {
        "edgeName": ScreenEdge.oppositeName(side)
      }),
      "ends": {
        "start": end,
        "end": end
      },
      "box": box
    })));
  }

  // How the submenu meets its parent's bar side, the stroke the parent grows
  // from: `joinOf`'s answer plus `pill` (the parent's pill at rest) and `own`
  // (the extent it took, as the parent's box stretches it), both null off a
  // pill; null where no end of the box joins the parent's bar side. `input`:
  // parent, sideParams, side, box, env, model
  function _parentJoinOf(input) {
    const parent = input.parent;
    const facts = input.sideParams;
    if (!((facts.joinTop && input.box.startJoined) || (facts.joinBottom && input.box.endJoined)))
      return null;
    const stretched = parent.box.onPill ? parent.box.stretch ?? parent.box.pill : null;
    let own = null;
    if (stretched)
      own = Object.assign({}, stretched, {
        "end": stretched.end ?? stretched.start + stretched.length
      });
    const toLeft = input.side === "left";
    const wall = input.box.x + (toLeft ? 0 : input.box.width);
    const join = root.joinOf({
      "wall": wall,
      "before": toLeft,
      "radius": input.env.radius,
      "stroke": input.env.strokeWidth,
      "merge": input.model.barsById[parent.attach.barId]?.mergeGap ?? 0,
      "own": own,
      "pills": own ? parent.attach.pills : [],
      "stretchFrom": parent.box.stretchFrom,
      "stretchTo": parent.box.stretchTo,
      "strokeFrom": parent.box.stretchFrom,
      "strokeTo": parent.box.stretchTo
    });
    return Object.assign(join, {
      "pill": own ? parent.box.pill : null,
      "own": own && {
        "start": own.start,
        "end": own.end
      }
    });
  }

  // What each end of a submenu meets: `{ start, end }` (y: top, bottom). An end
  // joins where the parent's bar side lies, runs flush where `place` says,
  // else is free; the fillet is the radius, 0 at an end `place` joined that runs
  // straight (the parent's box does, or the join has no fillet). `box` null
  // (no content): both free. `input`: parent, attach, sideParams, join, env
  function _submenuEndsOf(input, box) {
    const radius = input.env.radius;
    const straight = !box || input.parent.box.straight || !(input.join?.fillet ?? false);
    const end = (joins, flush, joined) => {
      let outcome = "free";
      if (box && joins)
        outcome = "join";
      else if (box && flush)
        outcome = "flush";
      return {
        "outcome": outcome,
        "line": null,
        "fillet": joined && straight ? 0 : radius,
        "sink": null,
        "sinkId": outcome === "join" ? (input.attach.barId || null) : null,
        "face": null,
        "rule": "sideByRoom",
        "rules": {
          "fillet": null,
          "own": null
        }
      };
    };
    return {
      "start": end(box && input.sideParams.joinTop, box?.startFlush, box?.startJoined),
      "end": end(box && input.sideParams.joinBottom, box?.endFlush, box?.endJoined)
    };
  }

  // What the submenu asks of its parent's box: `{ top, bottom, joined,
  // startSquareCorner, endSquareCorner, startSquareNear, endSquareNear }`.
  // `top`/`bottom` are how far it reaches past the parent's side at each end
  // (px along y), `joined` whether it joins the parent's bar side, the corner
  // flags which of the parent's corners it squares (the ones of the side it
  // opens on: the far corner, and off a side edge the near one), decided from
  // the stretch's flags in `box` (`place`'s answer). `input`: parent, side
  function parentStretchOf(input, box) {
    const parent = input.parent;
    const edge = ScreenEdge.fromName(parent.edgeName);
    const vertical = edge === ScreenEdge.Left || edge === ScreenEdge.Right;
    const stretch = box.stretch;
    const squareTop = stretch?.startSquare ?? false;
    const squareBottom = stretch?.endSquare ?? false;
    const far = edge === ScreenEdge.Top ? squareBottom : squareTop;
    const near = !vertical && (edge === ScreenEdge.Top ? squareTop : squareBottom);
    const atStart = input.side === "left";
    return {
      "top": stretch ? Math.max(0, parent.box.y - stretch.start) : 0,
      "bottom": stretch ? Math.max(0, stretch.end - parent.box.y - parent.box.height) : 0,
      "joined": !vertical && (box.startJoined || box.endJoined),
      "startSquareCorner": vertical ? squareTop : atStart && far,
      "endSquareCorner": vertical ? squareBottom : !atStart && far,
      "startSquareNear": atStart && near,
      "endSquareNear": !atStart && near
    };
  }

  /**
   * How a submenu joined at its parent's bar side meets the stroke there
   * at its outer wall: with its fillet (and the corner past it) curving
   * into the stroke, or running straight up into it, squared. Decided from
   * where things rest, never as drawn. `input`:
   *   wall (the submenu's outer wall, at rest), before (it opens toward
   *   the edge's start), radius, stroke, merge (mergeGap)
   *   own: the parent's pill or island as its box stretches it ({ index,
   *     start, end, startSquare, endSquare, startJoined, endJoined }), or null
   *     off a pill (the border's or a solid bar's stroke)
   *   pills: every pill or island at rest ({ start, length }, indexed as
   *     the bar's), stretchFrom, stretchTo (where a stretch may reach)
   *   strokeFrom, strokeTo (off a pill: how far the stroke runs)
   * Returns { fillet, stretch (the parent's pill stretched for it, or
   * null), at (where along the edge that stretch reaches for it) }.
   * Where a pill shows past the wall and starts within the fillet, its
   * corner and `merge` of it (its own, or a neighbour), it's carried on
   * past the fillet and its corner, by the rule a pill bar's joined end
   * follows (EdgeAttach.pillJoinFilleted): a wall running straight into a
   * pill that carries on past it met it at a bare right angle. Otherwise
   * the pill runs to the wall and squares.
   */
  function joinOf(input) {
    const before = !!input.before, wall = input.wall, need = input.radius * 2;
    const sign = before ? -1 : 1;
    const own = input.own ?? null;
    if (!own)
      return {
        "fillet": before ? wall - need >= input.strokeFrom : wall + need <= input.strokeTo,
        "stretch": null,
        "at": null
      };
    // Its own as the box stretches it, beside the others at rest
    const pills = (input.pills ?? []).filter((q, i) => i !== own.index).concat([
      {
        "start": own.start,
        "length": own.end - own.start
      }
    ]);
    const carried = EdgeAttach.pillJoinFilleted({
      "pills": pills,
      "wall": wall,
      "atStart": !before,
      "radius": input.radius,
      "merge": input.merge ?? 0,
      "stroke": input.stroke
    });
    const grown = wall + sign * need;
    const limit = before ? input.stretchFrom : input.stretchTo;
    const fillet = carried && sign * (limit - grown) >= 0;
    const reach = before ? Math.max(wall, limit) : Math.min(wall, limit);
    const at = fillet ? grown : reach;
    const start = before ? Math.min(own.start, at) : own.start;
    const end = before ? own.end : Math.max(own.end, at);
    return {
      "fillet": fillet,
      "at": at,
      "stretch": {
        "index": own.index,
        "start": start,
        "end": end,
        "startSquare": (before && !fillet && at < own.start) || !!own.startSquare,
        "endSquare": (!before && !fillet && at > own.end) || !!own.endSquare,
        "startJoined": !!own.startJoined,
        "endJoined": !!own.endJoined
      }
    };
  }

  /**
   * A submenu placed along its parent's side (y on the screen), as a bar
   * popout is along a pill: the parent's box at rest is its pill, and the
   * content stays level with the hovered item, moved only to stay within
   * reach or nudged up to an end rather than leave an empty sliver
   * (EdgeAttach.place's `nudge`). `input`:
   *   attach ({ start, length }: the parent's side at rest), wanted (where
   *     the box would start, level with its item), length (the box's)
   *   joinTop, joinBottom (an end joins the stroke the parent grows from,
   *     at `joinLine`), freeTop, freeBottom (an end of the side with no
   *     corner, which a side short of room for its fillet runs flush to),
   *     growsUp (longer than the side, it hangs past its top instead)
   *   screenFrom, screenTo (the screen's room inside what's reserved)
   *   gap, stroke, radius
   * Any other end (a joined parent's) keeps a fillet and the parent's
   * corner clear of it. Returns EdgeAttach.place's result.
   */
  function place(input) {
    const need = ChromeEngine.filletMargin({
      "strokeWidth": input.stroke,
      "radius": input.radius
    }).margin + input.radius;
    const freeTop = input.freeTop ? 0 : need;
    const freeBottom = input.freeBottom ? 0 : need;
    const top = input.joinTop ? input.joinLine : input.attach.start + freeTop;
    const bottom = input.joinBottom ? input.joinLine : input.attach.start + input.attach.length - freeBottom;
    let aligned = input.wanted;
    if (!input.joinBottom)
      aligned = Math.min(aligned, input.screenTo - input.length);
    if (!input.joinTop)
      aligned = Math.max(aligned, input.screenFrom);
    return EdgeAttach.place({
      "pills": [
        {
          "start": input.attach.start,
          "length": input.attach.length,
          "startJoined": !!input.joinTop,
          "endJoined": !!input.joinBottom
        }
      ],
      "pillBar": true,
      "island": false,
      "merge": 0,
      "centre": aligned + input.length / 2,
      "aligned": aligned,
      "length": input.length,
      "joinStart": input.growsUp ? Math.min(top, bottom - input.length) : top,
      "joinEnd": bottom,
      "nudge": true,
      "gap": input.gap,
      "stroke": input.stroke,
      "radius": input.radius
    });
  }
}
