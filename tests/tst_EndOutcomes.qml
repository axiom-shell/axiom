import QtQuick
import QtTest
import qs.components.methods.placement

// EndOutcomes: the cell table of what an end meets. Every cell of the axes
// falls in one row, and each row's cell is held against literals worked by
// hand from the placement spec's D22.
TestCase {
  id: root

  name: "EndOutcomes"

  function _cells() {
    const axes = EndOutcomes.axes;
    const cells = [];
    for (const face of axes.face)
      for (const shown of axes.shown)
        for (const reserves of axes.reserves)
          for (const side of axes.side)
            cells.push({
              "face": face,
              "shown": shown,
              "reserves": reserves,
              "side": side
            });
    return cells;
  }

  function _rowsOf(cell) {
    return EndOutcomes.rows.filter(row => Object.keys(cell).every(axis => [].concat(row.when[axis]).indexOf(cell[axis]) >= 0));
  }

  function test_every_cell_falls_in_one_row() {
    const cells = root._cells();
    compare(cells.length, 56);
    for (const cell of cells)
      compare(root._rowsOf(cell).length, 1, JSON.stringify(cell));
    compare(EndOutcomes.rows.length, 11);
  }

  function test_a_row_with_no_cell_does_not_exist() {
    for (const row of EndOutcomes.rows)
      verify(root._cells().some(cell => root._rowsOf(cell)[0] === row), row.id);
  }

  readonly property var cases: [
    {
      "tag": "hidden bar is skipped, on either side",
      "cell": {
        "face": "pills",
        "shown": false,
        "reserves": false,
        "side": "own"
      },
      "then": "faceOfInnermostShown",
      "rule": "faceOfInnermostShown"
    },
    {
      "tag": "hidden bar, perpendicular and reserving",
      "cell": {
        "face": "none",
        "shown": false,
        "reserves": true,
        "side": "perpendicular"
      },
      "then": "faceOfInnermostShown",
      "rule": "faceOfInnermostShown"
    },
    {
      "tag": "border",
      "cell": {
        "face": "border",
        "shown": true,
        "reserves": false,
        "side": "perpendicular"
      },
      "then": {
        "outcome": "join",
        "sink": "frame"
      },
      "rule": "borderJoins"
    },
    {
      "tag": "open strip joins the border",
      "cell": {
        "face": "strip",
        "shown": true,
        "reserves": true,
        "side": "perpendicular"
      },
      "then": {
        "outcome": "join",
        "sink": "frame"
      },
      "rule": "stripJoinsBorder"
    },
    {
      "tag": "solid stroke",
      "cell": {
        "face": "stroke",
        "shown": true,
        "reserves": true,
        "side": "perpendicular"
      },
      "then": {
        "outcome": "join",
        "sink": "bar"
      },
      "rule": "solidStrokeJoins"
    },
    {
      "tag": "bare screen edge",
      "cell": {
        "face": "bare",
        "shown": true,
        "reserves": false,
        "side": "perpendicular"
      },
      "then": {
        "outcome": "join",
        "sink": "screen"
      },
      "rule": "bareEdgeJoins"
    },
    {
      "tag": "pill bar",
      "cell": {
        "face": "pills",
        "shown": true,
        "reserves": true,
        "side": "perpendicular"
      },
      "then": "pillJoinFilleted",
      "rule": "pillJoinFilleted"
    },
    {
      "tag": "reserving island bar: wall",
      "cell": {
        "face": "islands",
        "shown": true,
        "reserves": true,
        "side": "perpendicular"
      },
      "then": "wallFillet",
      "rule": "wallFillet"
    },
    {
      "tag": "reserving transparent bar: wall",
      "cell": {
        "face": "none",
        "shown": true,
        "reserves": true,
        "side": "perpendicular"
      },
      "then": "wallFillet",
      "rule": "wallFillet"
    },
    {
      "tag": "non-reserving shown bar is never covered",
      "cell": {
        "face": "none",
        "shown": true,
        "reserves": false,
        "side": "perpendicular"
      },
      "then": "shownBarNeverCovered",
      "rule": "shownBarNeverCovered"
    },
    {
      "tag": "island ends run flush",
      "cell": {
        "face": "islands",
        "shown": true,
        "reserves": false,
        "side": "own"
      },
      "then": {
        "outcome": "flush"
      },
      "rule": "islandEndsRunFlush"
    },
    {
      "tag": "past a transparent bar the box is free",
      "cell": {
        "face": "none",
        "shown": true,
        "reserves": true,
        "side": "own"
      },
      "then": {
        "outcome": "free"
      },
      "rule": "detachedOnce"
    },
    {
      "tag": "own pill bar lets the ends join",
      "cell": {
        "face": "pills",
        "shown": true,
        "reserves": true,
        "side": "own"
      },
      "then": {
        "outcome": "join"
      },
      "rule": "ownFaceLetsEndsJoin"
    },
    {
      "tag": "own bare edge lets the ends join",
      "cell": {
        "face": "bare",
        "shown": true,
        "reserves": false,
        "side": "own"
      },
      "then": {
        "outcome": "join"
      },
      "rule": "ownFaceLetsEndsJoin"
    }
  ]

  function test_cell_outcomes() {
    for (const c of root.cases)
      compare(EndOutcomes.outcomeOf(c.cell), {
        "then": c.then,
        "rule": c.rule
      }, c.tag);
  }
}
