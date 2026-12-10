pragma Singleton
import QtQuick
import qs.components.methods
import qs.components.methods.chrome

// One surface as drawn this frame (pure): what its ends touch
// (contactsOf), the pill grown to carry it (pillStretchOf, rule
// stretchCarriesFillets) and the part of the edge it covers (coverOf), from
// solve's result, `motion` and where it is drawn. PlacementEngine.drawn's
// producers. Calls EdgeAttach.joinOpening, EdgeAttach.progressStretch and
// ChromeEngine.opening.
QtObject {
  id: root

  // What a surface's ends touch at `motion.progress` (0..1, nothing before
  // it starts out), the start end first: `[{ sink, sinkId, edgeName (the
  // perpendicular edge touched), start, end, startFillet, endFillet,
  // outcome ("join" or "wall"), rule, coverTo (a join's) }]`, in whole px
  // along that edge, but a join's `coverTo`: where its cover runs to there
  // before rounding (the fillet's tip, or the far wall joined straight). A
  // join covers the stroke the surface's end runs into (joinOpening over
  // `state.surface`, left out while there is none); a wall touches the
  // windows' line, `start` = `end` = its `line`. `state`: edgeName (the
  // surface's), screenDepth (the screen's size across it) and `surface` (`{ from,
  // depth, cover: { start, end }, fillet: { start, end } }` as drawn, or null)
  function contactsOf(input) {
    const {
      result,
      motion,
      state
    } = input;
    if (motion.progress <= 0)
      return [];
    return ["start", "end"].map(side => root._contactOf(result.ends[side], side === "start", state)).filter(contact => contact !== null);
  }

  function _contactOf(end, atStart, state) {
    const side = atStart ? "start" : "end";
    const edgeName = ScreenEdge.endEdges(state.edgeName)[atStart ? 0 : 1];
    const contact = {
      "sink": end.sink,
      "sinkId": end.sinkId,
      "edgeName": edgeName,
      "startFillet": 0,
      "endFillet": 0,
      "outcome": end.outcome,
      "rule": end.rule
    };
    if (end.outcome === "wall")
      return Object.assign(contact, {
        "start": Math.round(end.line),
        "end": Math.round(end.line)
      });
    if (end.outcome !== "join" || !state.surface)
      return null;
    const s = state.surface;
    const join = EdgeAttach.joinOpening(state.edgeName, atStart, s.from, s.depth, s.cover[side], state.screenDepth, s.fillet[side]);
    const opening = ChromeEngine.opening(join);
    const coverTo = state.edgeName === "right" || state.edgeName === "bottom" ? join.start : join.end;
    return opening ? Object.assign(contact, {
      "start": opening.start,
      "end": opening.end,
      "startFillet": opening.startFillet ?? 0,
      "endFillet": opening.endFillet ?? 0,
      "coverTo": coverTo
    }) : null;
  }

  // The pill the box stands on, grown `motion.progress` of the way out to
  // carry its fillets (progressStretch): `[{ barId, pillId, start, end,
  // rule }]` in px from the pill's rest start, whole px (the pill-space stretch);
  // empty with no pill or no stretch
  function pillStretchOf(input) {
    const {
      result,
      motion
    } = input;
    const rest = result.box?.pill;
    const grown = rest ? EdgeAttach.progressStretch(rest, result.box.stretch, motion.progress) : null;
    return grown ? [Object.assign({
        "barId": result.attach.barId,
        "pillId": rest.id
      }, root.stretchCarriesFillets(rest, grown))] : [];
  }

  // A stretch `grown` (screen px, from progressStretch) as the pill `rest`
  // carries it: in px from that pill's start, on whole pixels. The stretch
  // is what carries the box's fillets past the pill's own ends
  function stretchCarriesFillets(rest, grown) {
    const stretch = Object.assign({}, grown, {
      "start": Math.round(grown.start - rest.start),
      "end": Math.round(grown.end - rest.start),
      "rule": "stretchCarriesFillets"
    });
    delete stretch.index;
    return stretch;
  }

  // The part of the edge the box covers, `{ start, end }` in screen px, or
  // null without a box
  function coverOf(input) {
    const {
      result
    } = input;
    return result.box ? {
      "start": Math.round(result.box.start),
      "end": Math.round(result.box.end)
    } : null;
  }
}
