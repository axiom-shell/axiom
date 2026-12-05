pragma Singleton

import QtQuick

// What an end of a surface does against what it meets, as one cell table
// (`rows`) read by outcomeOf: a row's `then` is the outcome, or the name of
// the function in SurfaceContext that decides it, and `rule` is the row's id.
// The perpendicular edge's band (`face`, `shown`, `reserves`) and the `side`
// (`perpendicular`: the end meets that edge; `own`: the edge the box hangs
// from) pick the cell. Pure.
QtObject {
  id: root

  // The axes of a cell.
  //   face       what the band is: border, stroke (a solid bar's), pills,
  //              islands, strip (an open menu zone), none (a transparent
  //              bar), bare (no band, no border)
  //   shown      the band is on screen
  //   reserves   the band keeps windows clear
  //   side       perpendicular: the end meets that edge's band; own: the
  //              band the box hangs from
  readonly property var axes: ({
      "face": ["border", "stroke", "pills", "islands", "strip", "bare", "none"],
      "shown": [true, false],
      "reserves": [true, false],
      "side": ["own", "perpendicular"]
    })

  readonly property var rows: [
    {
      "id": "faceOfInnermostShown",
      "when": {
        "face": ["border", "stroke", "pills", "islands", "strip", "bare", "none"],
        "shown": false,
        "reserves": [true, false],
        "side": ["perpendicular", "own"]
      },
      "then": "faceOfInnermostShown",
      "why": "A hidden bar is skipped: look at the next band outward on that edge, else the edge's face (I-6)."
    },
    {
      "id": "borderJoins",
      "when": {
        "face": "border",
        "shown": true,
        "reserves": [true, false],
        "side": "perpendicular"
      },
      "then": {
        "outcome": "join",
        "sink": "frame"
      },
      "why": "The border's stroke takes a joined end."
    },
    {
      "id": "stripJoinsBorder",
      "when": {
        "face": "strip",
        "shown": true,
        "reserves": [true, false],
        "side": "perpendicular"
      },
      "then": {
        "outcome": "join",
        "sink": "frame"
      },
      "why": "With a strip open, the end joins the border (I-4)."
    },
    {
      "id": "solidStrokeJoins",
      "when": {
        "face": "stroke",
        "shown": true,
        "reserves": [true, false],
        "side": "perpendicular"
      },
      "then": {
        "outcome": "join",
        "sink": "bar"
      },
      "why": "A solid bar's inner stroke takes it (border off)."
    },
    {
      "id": "bareEdgeJoins",
      "when": {
        "face": "bare",
        "shown": true,
        "reserves": [true, false],
        "side": "perpendicular"
      },
      "then": {
        "outcome": "join",
        "sink": "screen"
      },
      "why": "A bare screen edge: the end runs straight off it."
    },
    {
      "id": "pillJoinFilleted",
      "when": {
        "face": "pills",
        "shown": true,
        "reserves": [true, false],
        "side": "perpendicular"
      },
      "then": "pillJoinFilleted",
      "why": "The end joins the pill bar's far stroke, filleted where a pill carries on (D26)."
    },
    {
      "id": "wallFillet",
      "when": {
        "face": ["none", "islands"],
        "shown": true,
        "reserves": true,
        "side": "perpendicular"
      },
      "then": "wallFillet",
      "why": "A reserving bar with nothing to join: the end stops at the windows' line."
    },
    {
      "id": "shownBarNeverCovered",
      "when": {
        "face": ["none", "islands"],
        "shown": true,
        "reserves": false,
        "side": "perpendicular"
      },
      "then": "shownBarNeverCovered",
      "why": "A shown bar is never covered, reserving or not (I-6); line and fillet from wallFillet."
    },
    {
      "id": "islandEndsRunFlush",
      "when": {
        "face": "islands",
        "shown": true,
        "reserves": [true, false],
        "side": "own"
      },
      "then": {
        "outcome": "flush"
      },
      "why": "An island's ends never join: a side runs flush into the island."
    },
    {
      "id": "detachedOnce",
      "when": {
        "face": "none",
        "shown": true,
        "reserves": [true, false],
        "side": "own"
      },
      "then": {
        "outcome": "free"
      },
      "why": "Past a transparent bar the box is its own."
    },
    {
      "id": "ownFaceLetsEndsJoin",
      "when": {
        "face": ["border", "stroke", "pills", "strip", "bare"],
        "shown": true,
        "reserves": [true, false],
        "side": "own"
      },
      "then": {
        "outcome": "join"
      },
      "why": "The own edge lets the perpendicular cell decide."
    }
  ]

  // The cell of `band` and `side`: {then, rule}, `then` as the row has it
  // (an outcome, or a function's name) and `rule` the row's id
  function outcomeOf({
    face,
    shown,
    reserves,
    side
  }) {
    const cell = {
      face,
      shown,
      reserves,
      side
    };
    const row = root.rows.find(candidate => Object.keys(cell).every(axis => [].concat(candidate.when[axis]).indexOf(cell[axis]) >= 0));
    return {
      "then": row.then,
      "rule": row.id
    };
  }
}
