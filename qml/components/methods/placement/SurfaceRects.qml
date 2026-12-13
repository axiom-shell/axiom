pragma Singleton
import QtQuick
import qs.components.methods
import qs.components.methods.chrome

// The rects a surface takes on the screen (pure): its window's exclusion
// rule (exclusionRuleOf), box (surfaceRectOf, a free menu's freeMenuPlaceOf),
// window (surfaceWindowOf) and footprint, and where a box sliding in draws
// itself and where its window does (overBarsSplitOf, its line from
// overBarsAtFrameLine and overBarsAtDock), PlacementEngine.overBarsOf's
// producer.
QtObject {
  id: root

  /**
   * The exclusion rule a surface's window follows off fullscreen, the one
   * list of the surfaces whose window lies over the bars: a bar popout, a
   * free menu and a submenu ignore them, a dock is normal while it reserves,
   * any other ignores them where the compositor reports what is reserved,
   * else is normal. `input`: request, env
   */
  function exclusionRuleOf(input) {
    const surface = input.request.surface;
    if (surface === "barPopout" || surface === "freeMenu" || surface === "submenu")
      return "exclusionIgnoredOverBars";
    if (surface === "dock")
      return "exclusionNormalWhileReserving";
    return input.env.supports.reservedReport ? "exclusionIgnoredWhereReported" : "exclusionNormalWithoutReport";
  }

  /**
   * The box's place across its edge and its rect on the screen: `{ near,
   * far, x, y, width, height }`, `near`/`far` px from the screen edge. It
   * starts past its attach edge as _filletsOf says, shifted by what other
   * programs reserve on its edge and its start side (_foreignShiftOn). `input`:
   * request, model, env, ends, box (`layout`'s)
   */
  function surfaceRectOf(input) {
    const {
      request,
      env,
      box
    } = input;
    const depth = request.content.depth;
    const near = box.attachAt + root._filletsOf(input).lead + root._foreignShiftOn(input, request.edgeName);
    return Object.assign({
      "near": near,
      "far": near + depth
    }, ScreenEdge.rectFrom({
      "edge": ScreenEdge.fromName(request.edgeName),
      "width": env.screen.width,
      "height": env.screen.height,
      "back": 0,
      "start": box.start + root._foreignShiftOn(input, ScreenEdge.endEdges(request.edgeName)[0]),
      "near": near,
      "length": box.end - box.start,
      "depth": depth
    }));
  }

  // How a box's ends curve into the attach edge, as SurfaceOutline.metrics
  // has it: whether each end is filleted, the room each takes along the edge,
  // whether the corner radius is too tight for a fillet (`sharp`) and how far
  // past its attach edge the box starts (`lead`): a detached one half a
  // connector gap, an attached one that gap or less, as little as its
  // fillets and the stroke need beyond its depth. `input`: request, env,
  // ends, box
  function _filletsOf(input) {
    const {
      env,
      ends,
      box
    } = input;
    const half = env.strokeWidth / 2;
    const margin = radius => ChromeEngine.filletMargin({
        "strokeWidth": env.strokeWidth,
        "radius": radius
      });
    const filleted = (end, joined, flush) => !joined && !flush && !box.straight && margin(end.fillet).rule !== "tooTightForFillet";
    const startFilleted = filleted(ends.start, box.startJoined, box.startFlush);
    const endFilleted = filleted(ends.end, box.endJoined, box.endFlush);
    const radii = [startFilleted && ends.start.fillet, endFilleted && ends.end.fillet].filter(radius => radius !== false);
    const fillet = radii.length > 0 ? Math.max(...radii) + half : 0;
    const corner = Math.max(0, env.radius - half);
    return {
      "startFilleted": startFilleted,
      "endFilleted": endFilleted,
      "startMargin": startFilleted ? margin(ends.start.fillet).margin : 0,
      "endMargin": endFilleted ? margin(ends.end.fillet).margin : 0,
      "sharp": margin(env.radius).rule === "tooTightForFillet",
      "lead": box.detached ? env.connectorGap / 2 : Math.max(0, Math.min(env.connectorGap / 2, Math.ceil(fillet + corner + half - input.request.content.depth)))
    };
  }

  // How far what other programs reserve on an edge shifts a surface, px
  // (none for a window over the bars). `input`: request, model, env
  function _foreignShiftOn(input, edgeName) {
    return root.exclusionRuleOf(input) === "exclusionIgnoredOverBars" ? 0 : input.model.edges[edgeName].foreign;
  }

  // What the compositor keeps a window that obeys it off on an edge, px: bars', menus',
  // other programs' and docks' space (not its own; a dock's window only its own edge's: reserving
  // windows are arranged in turn, so another edge's dock may not push it). `input`: request, model, dockZone
  function _exclusiveOn(input, edgeName) {
    const edge = input.model.edges[edgeName];
    return edge.reserved + edge.menuZone + (input.request.surface === "dock" && edgeName !== input.request.edgeName ? 0 : input.dockZone[edgeName]) + edge.foreign;
  }

  // A free menu's place `{ room, box, slideEdge }` (FreeMenuPlace's): `room` its
  // free area, with the work area's rule; `box` null without content.
  // The free area lies inside the work area and each edge's bars line plus the gap
  // (a shown bar's inner side or the frame line). `input`: request, model, env
  function freeMenuPlaceOf(input) {
    const {
      request,
      model,
      env
    } = input;
    const area = model.workArea;
    const work = {
      "top": area.y,
      "left": area.x,
      "bottom": env.screen.height - area.y - area.height,
      "right": env.screen.width - area.x - area.width
    };
    const inset = side => {
      const edge = model.edges[side];
      const shown = edge.stack.map(id => edge.bands.find(band => band.owner === id)).filter(band => band.shown);
      return Math.max(work[side], Math.max(edge.frameLine, ...shown.map(band => band.far)) + env.gapsOut[side]);
    };
    const box = {
      "width": request.content?.length ?? 0,
      "height": request.content?.depth ?? 0
    };
    const place = FreeMenuPlace.place({
      "width": env.screen.width,
      "height": env.screen.height,
      "insets": {
        "top": inset("top"),
        "bottom": inset("bottom"),
        "left": inset("left"),
        "right": inset("right")
      },
      "box": box,
      "opener": request.opener ? Object.assign({}, request.opener, {
        "edge": request.opener.edgeName
      }) : null,
      "anchor": Object.assign({}, request.anchor, {
        "at": request.anchor?.kind
      }),
      "cursor": request.cursor,
      "spot": request.spot
    });
    return {
      "room": Object.assign({
        "rule": area.rule
      }, place.room),
      "box": request.content ? Object.assign({
        "x": place.x,
        "y": place.y
      }, box) : null,
      "slideEdge": place.slideEdge
    };
  }

  /**
   * The layer window a box sits in: `{ anchors, margins, size, exclusion,
   * rule }`, `margins` whole px, `size` 0 along a side it is stretched on,
   * `exclusion` "normal" or "ignore" (exclusionRuleOf; over a fullscreen
   * window "ignore"). An edge surface's window spans its edge, from its
   * attach edge (less its backfill and the way it slides in from; a bar
   * popout's from the screen edge, margins 0) to the box's far side; a
   * toast's and a free menu's spans the screen. Margins are from the screen
   * edge, less the compositor's zone there (_exclusiveOn) where the window
   * obeys it; rounded down, the size up, so the window covers the box.
   * `input`: request, model, env, frame, box, slideDistance, dockZone, bare, insets (a toast's), slideEdge
   */
  function surfaceWindowOf(input) {
    const rule = input.bare ? "edgesBareOverFullscreen" : root.exclusionRuleOf(input);
    const exclusion = input.bare ? "ignore" : root[rule](input);
    const screenMargins = root._windowMarginsOf(input);
    const zone = side => exclusion === "normal" ? root._exclusiveOn(input, side) : 0;
    const margins = {};
    for (const side of ["top", "right", "bottom", "left"])
      margins[side] = screenMargins.anchors[side] ? Math.floor(screenMargins.margins[side] - zone(side)) : 0;
    const size = {
      "width": 0,
      "height": 0
    };
    if (screenMargins.edge) {
      const name = input.request.edgeName;
      size[name === "left" || name === "right" ? "width" : "height"] = Math.ceil(input.box.far - margins[name] - zone(name));
    }
    return {
      "anchors": screenMargins.anchors,
      "margins": margins,
      "size": size,
      "exclusion": exclusion,
      "rule": rule
    };
  }

  // Ignores the bars where the compositor reports what is reserved
  function exclusionIgnoredWhereReported() {
    return "ignore";
  }

  // Keeps off what is reserved where there is no report
  function exclusionNormalWithoutReport() {
    return "normal";
  }

  // Lies over the bars
  function exclusionIgnoredOverBars() {
    return "ignore";
  }

  // Keeps off what is reserved while it reserves space itself
  function exclusionNormalWhileReserving() {
    return "normal";
  }

  // A window's anchors and its margins from the screen edges, before the
  // compositor's zones come off, and whether it spans only its edge (`edge`).
  // A toast's spans its slot area, its slide edge's margin on the screen edge
  // (past what other programs reserve) while detached. `input`: as surfaceWindowOf
  function _windowMarginsOf(input) {
    const {
      request,
      model,
      frame,
      box
    } = input;
    const sides = ["top", "right", "bottom", "left"];
    const all = value => sides.reduce((sets, side) => Object.assign(sets, {
          [side]: value
        }), {});
    const margins = all(0);
    if (request.surface === "toast") {
      const slide = input.slideEdge.edgeName;
      sides.forEach(side => margins[side] = side === slide && request.detached ? model.edges[slide].foreign : input.insets[side]);
    }
    if (request.surface === "toast" || request.surface === "freeMenu")
      return {
        "anchors": all(true),
        "margins": margins,
        "edge": false
      };
    const name = request.edgeName;
    const vertical = name === "left" || name === "right";
    const [startName, endName] = ScreenEdge.endEdges(name);
    const beside = (side, inset) => model.edges[side].reserved + model.edges[side].menuZone + root._foreignShiftOn(input, side) - inset;
    margins[name] = box.attachAt - box.backfill - input.slideDistance + root._foreignShiftOn(input, name);
    margins[startName] = beside(startName, frame.startEnd.strokeInset);
    margins[endName] = beside(endName, frame.endEnd.strokeInset);
    return {
      "anchors": {
        "top": name === "top" || vertical,
        "right": name === "right" || !vertical,
        "bottom": name === "bottom" || vertical,
        "left": name === "left" || !vertical
      },
      "margins": request.surface === "barPopout" ? all(0) : margins,
      "edge": true
    };
  }

  /**
   * What a surface covers, as rects on the screen: `{ rects, problems }`.
   * SurfaceOutline.footprint's rule (its metrics worked out by _filletsOf):
   * the box reaching back to its attach edge, the fillets beside it there
   * (their whole squares), a joined end's fillet past its far side unless it
   * runs straight into what it joins, the backfill row; detached, the box
   * alone; empty rects dropped. A toast's and a free menu's is its box.
   * `input`: request, model, env, frame, ends, box, window, slideDistance,
   * dockZone
   */
  function footprintOf(input) {
    const request = input.request, env = input.env, box = input.box;
    if (request.surface === "toast" || request.surface === "freeMenu")
      return {
        "rects": PopoutGeometry.offset([box], {
          "x": 0,
          "y": 0
        }),
        "problems": []
      };
    const name = request.edgeName;
    const edge = ScreenEdge.fromName(name);
    const half = env.strokeWidth / 2;
    const fillets = root._filletsOf(input);
    const startJoins = box.startJoined && !input.frame?.startEnd.straight && !fillets.sharp && input.ends.start.fillet > 0;
    const endJoins = box.endJoined && !input.frame?.endEnd.straight && !fillets.sharp && input.ends.end.fillet > 0;
    const back = box.detached ? 0 : box.backfill;
    const slide = box.detached ? input.slideDistance : 0;
    const depth = request.content.depth;
    const along = box.end - box.start;
    const boxStart = slide + fillets.lead;
    const alongLength = fillets.startMargin + along + fillets.endMargin;
    const itemDepth = back + boxStart + depth + env.connectorGap / 2 + (startJoins || endJoins ? env.radius : 0);
    const vertical = name === "left" || name === "right";
    const item = {
      "edge": edge,
      "width": vertical ? itemDepth : alongLength,
      "height": vertical ? alongLength : itemDepth,
      "back": back
    };
    const rect = (u, v, length, deep) => ScreenEdge.rectFrom(Object.assign({
        "start": u,
        "near": v,
        "length": length,
        "depth": deep
      }, item));
    const farV = boxStart + depth - half;
    const square = env.radius + half;
    const rects = box.detached ? [rect(fillets.startMargin, boxStart, along, depth)] : [rect(fillets.startMargin, 0, along, boxStart + depth), fillets.startFilleted && fillets.startMargin > 0 && rect(0, 0, fillets.startMargin, input.ends.start.fillet + half), fillets.endFilleted && fillets.endMargin > 0 && rect(fillets.startMargin + along, 0, fillets.endMargin, input.ends.end.fillet + half), startJoins && rect(0, farV, square, square), endJoins && rect(alongLength - square, farV, square, square), back > 0 && rect(0, -back, alongLength, back)].filter(r => r && r.width > 0 && r.height > 0);
    return root._placedOf(input, rects, item);
  }

  // A surface's rects (in its item, `{ edge, width, height, back }`) put on
  // the screen at the layer's origin plus where the surface lies in its
  // window, else where the model puts it (`originEstimated`): `{ rects,
  // problems }`. `input`: as footprintOf
  function _placedOf(input, rects, item) {
    const request = input.request, env = input.env, box = input.box;
    const name = request.edgeName;
    const vertical = name === "left" || name === "right";
    const slide = box.detached ? input.slideDistance : 0;
    const length = vertical ? item.height : item.width;
    const depth = vertical ? item.width : item.height;
    const modelled = ScreenEdge.rectFrom({
      "edge": item.edge,
      "width": env.screen.width,
      "height": env.screen.height,
      "back": 0,
      "start": box.surfaceStart + root._foreignShiftOn(input, ScreenEdge.endEdges(name)[0]),
      "near": box.attachAt - box.backfill - slide + root._foreignShiftOn(input, name),
      "length": length,
      "depth": depth
    });
    const origin = request.origin;
    let at = modelled;
    if (origin?.known) {
      const window = root._windowOriginOf(input);
      at = {
        "x": origin.x + modelled.x - window.x,
        "y": origin.y + modelled.y - window.y
      };
    }
    return {
      "rects": PopoutGeometry.offset(rects, at),
      "problems": origin && !origin.known ? [
        {
          "code": "originEstimated",
          "key": request.id,
          "detail": "the footprint's origin is where the model puts the window, not the layer's own"
        }
      ] : []
    };
  }

  // Where a window's top left lies on the screen from its anchors, margins and size (the layer's own size where the request's origin gives it, the window it is of its `window` where this cut isn't it;
  // the compositor's zones added back for one that obeys them). `input`: request, window, env, model, dockZone
  function _windowOriginOf(input) {
    const origin = input.request.origin, window = origin?.window ?? input.window, screen = input.env.screen;
    const size = origin?.width > 0 && origin?.height > 0 ? origin : window.size;
    const at = side => window.margins[side] + (window.exclusion === "normal" ? root._exclusiveOn(input, side) : 0);
    return {
      "x": window.anchors.left ? at("left") : screen.width - at("right") - size.width,
      "y": window.anchors.top ? at("top") : screen.height - at("bottom") - size.height
    };
  }

  /**
   * Where a box sliding in from screen edge `result.slideEdge.edgeName`
   * draws itself and where the backing window does: `{ over: the rect from
   * that edge to the line, past: the rest of the screen, rule }`, rects
   * { x, y, width, height } on the screen, or null where nothing is split.
   * `result` (a solve answer's fields): slideEdge `{ edgeName }`, frameLine
   * (the inner side of what's on the edge, px from it), screen `{ width,
   * height }`, attach `{ detached }`, rules `{ ends }` (over a fullscreen
   * window: "edgesBareOverFullscreen"), footprint (its resting box, rects on
   * the screen; `input.footprint` a set member's instead); `docks`: each shown
   * dock's footprint (rects on the screen), already filtered by the caller.
   * In order: an attached box, or one over a fullscreen window, isn't split
   * (it grows from its bar or border; nothing lies under it). Its slide
   * path is each footprint rect stretched to the screen edge. The line is
   * the frame line, or nearer the edge where the resting box starts nearer
   * (one standing on a transparent bar's inner accent line), or, if the
   * path touches a dock, that dock's inner side. No line, no split. So at
   * rest no box lies in `over`: a dock between it and the edge is crossed,
   * one it overlaps gives way. `rule` is overBarsAtDock where a dock sets
   * the line, else overBarsAtFrameLine.
   */
  function overBarsSplitOf(input) {
    const {
      result
    } = input;
    if (!result.attach.detached || result.rules.ends === "edgesBareOverFullscreen")
      return null;
    const atFrame = root.overBarsAtFrameLine(input);
    const atDock = root.overBarsAtDock(input);
    const line = Math.max(atFrame, atDock ?? -Infinity);
    if (line <= 0)
      return null;
    const s = root._slideOf(result, input.footprint ?? result.footprint);
    const L = s.vertical ? s.height : s.width;
    const D = s.vertical ? s.width : s.height;
    return {
      "over": ScreenEdge.rectFrom({
        "edge": s.edge,
        "width": s.width,
        "height": s.height,
        "back": 0,
        "start": 0,
        "near": 0,
        "length": L,
        "depth": line
      }),
      "past": ScreenEdge.rectFrom({
        "edge": s.edge,
        "width": s.width,
        "height": s.height,
        "back": 0,
        "start": 0,
        "near": line,
        "length": L,
        "depth": D - line
      }),
      "rule": atDock !== null && atDock > atFrame ? "overBarsAtDock" : "overBarsAtFrameLine"
    };
  }

  // The line from the frame line, capped at the resting footprint's near
  // side (a box standing nearer the edge than the frame line); px from the
  // screen edge
  function overBarsAtFrameLine(input) {
    const {
      result
    } = input;
    const footprint = input.footprint ?? result.footprint;
    const s = root._slideOf(result, footprint);
    return Math.min(result.frameLine, ...footprint.map(s.near));
  }

  // The line from the docks: the farthest crossed dock's inner side, px from
  // the screen edge, or null where the slide path crosses none
  function overBarsAtDock(input) {
    const {
      result,
      docks
    } = input;
    const s = root._slideOf(result, input.footprint ?? result.footprint);
    const crossed = docks.filter(footprint => PopoutGeometry.intersects(s.path, footprint));
    return crossed.length > 0 ? Math.max(...[].concat(...crossed.map(footprint => footprint.map(s.far)))) : null;
  }

  // A sliding box's geometry from a solve answer's fields and the `footprint`
  // it splits: the screen edge (ScreenEdge) and size, whether it slides along
  // a column, `far`/`near` a rect's far and near side px from the screen edge,
  // `path` each footprint rect stretched to the screen edge
  function _slideOf(result, footprint) {
    const edge = ScreenEdge.fromName(result.slideEdge.edgeName);
    const w = result.screen.width;
    const h = result.screen.height;
    const vertical = edge === ScreenEdge.Left || edge === ScreenEdge.Right;
    const u = r => vertical ? r.y : r.x;
    const len = r => vertical ? r.height : r.width;
    const far = r => {
      switch (edge) {
      case ScreenEdge.Top:
        return r.y + r.height;
      case ScreenEdge.Bottom:
        return h - r.y;
      case ScreenEdge.Left:
        return r.x + r.width;
      default:
        return w - r.x;
      }
    };
    return {
      "edge": edge,
      "width": w,
      "height": h,
      "vertical": vertical,
      "far": far,
      "near": r => far(r) - (vertical ? r.width : r.height),
      "path": footprint.map(r => ScreenEdge.rectFrom({
          "edge": edge,
          "width": w,
          "height": h,
          "back": 0,
          "start": u(r),
          "near": 0,
          "length": len(r),
          "depth": far(r)
        }))
    };
  }
}
