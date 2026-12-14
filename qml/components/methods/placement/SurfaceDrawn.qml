pragma Singleton
import QtQuick
import qs.components.methods
import qs.components.methods.chrome

// One surface as drawn this frame (pure): what its ends touch
// (contactsOf), the pill grown to carry it (pillStretchOf, rule
// stretchCarriesFillets) and the part of the edge it covers (coverOf), from
// solve's result, `motion` and where it is drawn. PlacementEngine.drawn's
// producers. A submenu's `motion` is `{ progress (its own), parent: { progress } }`:
// its join is drawn once both are out, and its pill reach (the parent's pill
// carried out to its wall, from `result.join`) from the moment it has a join.
// Calls EdgeAttach.joinOpening and ChromeEngine.opening.
QtObject {
  id: root

  // One surface as drawn this frame, `{ contacts, stretch, cover }`, from
  // `solve`'s `result`, `motion` and `state`
  function surfaceDrawnOf(input) {
    return {
      "contacts": root.contactsOf(input),
      "stretch": root.pillStretchOf(input),
      "cover": root.coverOf(input)
    };
  }

  // What a surface's ends touch at `motion.progress` (0..1, nothing before
  // it starts out), the start end first: `[{ sink, sinkId, edgeName (the
  // perpendicular edge touched), start, end, startFillet, endFillet,
  // outcome ("join" or "wall"), rule, coverTo (a join's) }]`, in whole px
  // along that edge, but a join's `coverTo`: where its cover runs to there
  // before rounding (the fillet's tip, or the far wall joined straight). A
  // join covers the stroke the surface's end runs into (joinOpening over
  // `state.surface`, left out while there is none); a wall touches the
  // windows' line, `start` = `end` = its `line`. `state`: edgeName (the
  // surface's), screenDepth (the screen's size across it) and `surface` (`{ acrossAt,
  // depth, cover: { start, end }, fillet: { start, end } }` as drawn, or null)
  function contactsOf(input) {
    const {
      result,
      motion,
      state
    } = input;
    if (motion.progress <= 0 || (motion.parent && motion.parent.progress <= 0))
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
    const join = EdgeAttach.joinOpening({
      "edgeName": state.edgeName,
      "atStart": atStart,
      "acrossAt": s.acrossAt,
      "depth": s.depth,
      "cover": s.cover[side],
      "span": state.screenDepth,
      "fillet": s.fillet[side]
    });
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
  // empty with no pill or no stretch. A submenu's (`result.join.stretch` set) is
  // its parent's pill grown out toward its outer wall: the tip lies
  // `1 - motion.progress` of the way from the attach line to the wall short
  // of where the join rests (`join.at`), never inside the parent's own extent
  // (`join.own`), which it is at progress 0; the pill is `join.pill`
  function pillStretchOf(input) {
    const {
      result,
      motion
    } = input;
    const join = result.join;
    if (join?.stretch) {
      const toLeft = result.side === "left";
      const slide = (1 - motion.progress) * (result.box.far - result.box.attachAt);
      const tip = toLeft ? join.at + slide : join.at - slide;
      const own = toLeft ? join.own.start : join.own.end;
      let reach = own;
      if (motion.progress > 0)
        reach = toLeft ? Math.min(own, tip) : Math.max(own, tip);
      return [Object.assign({
          "barId": result.attach.barId,
          "pillId": join.pill.id
        }, root.stretchCarriesFillets(join.pill, Object.assign({}, join.stretch, toLeft ? {
          "start": reach
        } : {
          "end": reach
        })))];
    }
    const rest = result.box?.pill;
    const grown = rest ? root.progressStretch(rest, result.box.stretch, motion.progress) : null;
    return grown ? [Object.assign({
        "barId": result.attach.barId,
        "pillId": rest.id
      }, root.stretchCarriesFillets(rest, grown))] : [];
  }

  // A pill (or island) stretch `target` ({ start, end, ... }) as drawn
  // `progress` (0..1) of the way out from the pill's own span `rest`
  // ({ start, length }), its flags kept: a surface's pill grows out to
  // carry it, and draws back after it, at the pace the surface sets
  // (PillStretch). Null with nothing grown (none, or progress 0).
  function progressStretch(rest, target, progress) {
    if (!target || !rest || progress <= 0)
      return null;
    const p = Math.min(1, progress);
    const restEnd = rest.start + rest.length;
    return Object.assign({}, target, {
      "start": rest.start - Math.max(0, rest.start - target.start) * p,
      "end": restEnd + Math.max(0, target.end - restEnd) * p
    });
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
