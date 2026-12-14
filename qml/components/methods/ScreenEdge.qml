pragma Singleton
import QtQuick

// The four screen edges as numbers, for everything that sits on one (bars,
// docks, OSDs, the launcher, popouts, edge menus, the border), and their
// names in config. The order is a contract: code indexes arrays by it.
QtObject {
  id: root

  enum Edge {
    Top,
    Bottom,
    Left,
    Right
  }

  readonly property var _names: ["top", "bottom", "left", "right"]

  // How deep a hover strip on a screen edge is, in px (EdgeTriggerWindow, a
  // hidden bar's edge strip): one fixed size, not a setting
  readonly property int triggerSize: 4

  // A ScreenEdge as the edge names config, zones and Hyprland use: "top" |
  // "bottom" | "left" | "right"
  function name(edge) {
    return root._names[edge];
  }

  // The ScreenEdge an edge name stands for (name's inverse), -1 for
  // anything else
  function fromName(edgeName) {
    return root._names.indexOf(edgeName);
  }

  // The ScreenEdge of an edge in config ("top" | "bottom" | "left" |
  // "right"), Top for anything else
  function fromConfig(edgeName) {
    return Math.max(ScreenEdge.Top, root.fromName(edgeName));
  }

  // The edge across the screen from a ScreenEdge
  function opposite(edge) {
    return [ScreenEdge.Bottom, ScreenEdge.Top, ScreenEdge.Right, ScreenEdge.Left][edge];
  }

  // Where something on a screen edge (its name: "top", …) sits, 0-1 from
  // the screen's top left: `along` the edge from its start (left/top) and
  // `across` the screen from it
  function edgeSpot(edgeName, along, across) {
    switch (edgeName) {
    case "top":
      return Qt.point(along, across);
    case "left":
      return Qt.point(across, along);
    case "right":
      return Qt.point(1 - across, along);
    }
    return Qt.point(along, 1 - across);
  }

  // edgeSpot's inverse: the edge nearest a spot (0-1 from the top left,
  // clamped), as { edge (its name), along, across (0-0.5) }. A spot as
  // near another edge as `preferEdge` (a name) keeps that one, so the
  // middle doesn't flip edges.
  function spotPlace(x, y, preferEdge) {
    const sx = Math.max(0, Math.min(1, x));
    const sy = Math.max(0, Math.min(1, y));
    const away = {
      "top": sy,
      "bottom": 1 - sy,
      "left": sx,
      "right": 1 - sx
    };
    const nearest = Math.min(sy, 1 - sy, sx, 1 - sx);
    const tied = root._names.filter(name => away[name] - nearest < 1e-9);
    const edge = tied.includes(preferEdge) ? preferEdge : tied[0];
    return {
      "edge": edge,
      "along": edge === "top" || edge === "bottom" ? sx : sy,
      "across": nearest
    };
  }

  // An edge-local point (`along` the edge, `across` away from it, `back`
  // behind it) in the coordinates of an item `width` by `height`:
  // `{ edge, width, height, back, along, across }` -> { x, y }
  function toItem(input) {
    const {
      edge,
      width,
      height,
      back,
      along,
      across
    } = input;
    switch (edge) {
    case ScreenEdge.Left:
      return {
        "x": across + back,
        "y": along
      };
    case ScreenEdge.Right:
      return {
        "x": width - across - back,
        "y": along
      };
    case ScreenEdge.Bottom:
      return {
        "x": along,
        "y": height - across - back
      };
    default:
      return {
        "x": along,
        "y": across + back
      };
    }
  }

  // How far past its automatic gap a box `depth` deep held `distance`
  // (0-0.5) off a screen edge sits: `distance` of the `room` left across the
  // screen, less its depth, so 0.5 centres it (ScreenEdgeManager.heldGaps in
  // px, edgeBox in fractions of the screen)
  function heldAcross(distance, room, depth) {
    return distance > 0 ? Math.min(distance, 0.5) * Math.max(0, room - depth) : 0;
  }

  // A box `width` × `height` (fractions of the screen) sitting on the screen
  // edge like an edge surface: centred `along` it (0-1 from its start) and
  // held `distance` (0-0.5) off it as heldAcross puts it, kept on screen:
  // `{ edge (a config edge name), along, distance, width, height }` ->
  // { x, y, width, height } in fractions of the screen
  function edgeBox(input) {
    const {
      edge,
      along,
      distance,
      width,
      height
    } = input;
    const sideways = edge === "left" || edge === "right";
    const length = sideways ? height : width;
    const depth = sideways ? width : height;
    return root.rectFrom({
      "edge": root.fromConfig(edge),
      "width": 1,
      "height": 1,
      "back": 0,
      "start": Math.max(0, Math.min(along - length / 2, 1 - length)),
      "near": root.heldAcross(distance, 1, depth),
      "length": length,
      "depth": depth
    });
  }

  // An edge-local rect (from `start` along the edge, `near` across it,
  // `length` by `depth`) in the item's coordinates:
  // `{ edge, width, height, back, start, near, length, depth }` ->
  // { x, y, width, height }
  function rectFrom(input) {
    const {
      edge,
      width,
      height,
      back,
      start,
      near,
      length,
      depth
    } = input;
    const frame = {
      "edge": edge,
      "width": width,
      "height": height,
      "back": back
    };
    const a = root.toItem(Object.assign({}, frame, {
      "along": start,
      "across": near
    }));
    const b = root.toItem(Object.assign({}, frame, {
      "along": start + length,
      "across": near + depth
    }));
    return {
      "x": Math.min(a.x, b.x),
      "y": Math.min(a.y, b.y),
      "width": Math.abs(b.x - a.x),
      "height": Math.abs(b.y - a.y)
    };
  }
}
