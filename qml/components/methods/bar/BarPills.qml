pragma Singleton

import QtQuick

// A bar's pills and islands (pure): its widgets' groups merged into pills,
// their rects, end reaches and stretches, and the island shapes drawn from
// them.
QtObject {
  id: root

  // A bar's groups joined: `spans` ({ start, end } along the bar, any
  // order) are its groups of widgets, a group being a run of widgets
  // between a section's ends and its spacers (a spacer given room splits
  // one). Neighbouring groups at most `mergeGap` apart join into one, the
  // rule pills and islands share (merged runs join by sectionJoins'
  // rule instead). -> [{ start,
  // end, members }] in order along the bar, `members` the indices into
  // `spans` each holds.
  function mergeGroups(spans, mergeGap) {
    const sorted = (spans ?? []).map((span, i) => ({
          "start": span.start,
          "end": span.end,
          "members": [i]
        })).sort((a, b) => a.start - b.start);
    const joined = [];
    sorted.forEach(span => {
      const last = joined[joined.length - 1];
      if (!last || span.start - last.end > mergeGap) {
        joined.push(span);
      } else {
        last.end = Math.max(last.end, span.end);
        last.members.push(span.members[0]);
      }
    });
    return joined;
  }

  // The pills along a pill bar `length` long, one per joined group
  // (mergeGroups): grown by `gap` (its widgets' room to the pill's free
  // ends), any then less than `apart` apart (no room for the fillets
  // between them) drawn as one. A pill whose end reaches within `reach`
  // of the bar's end there (the stroke it covers) runs on to it and joins
  // it, where that end is joinable (`joinable`: [start, end], BarEnds'
  // `joinable`): the frame stands in for its gap. -> [{ start, length,
  // startJoined, endJoined }]
  function pillRects(groups, gap, apart, reach, length, joinable) {
    const grown = (groups ?? []).map(g => ({
          "start": g.start - gap,
          "end": g.end + gap
        })).sort((a, b) => a.start - b.start);
    return root._mergeSpans(grown, apart).map(m => {
      const startJoined = !!joinable?.[0] && m.start <= reach;
      const endJoined = !!joinable?.[1] && m.end >= length - reach;
      let start = m.start, end = m.end;
      if (startJoined)
        start = 0;
      if (endJoined)
        end = length;
      return {
        "start": start,
        "length": end - start,
        "startJoined": startJoined,
        "endJoined": endJoined
      };
    });
  }

  // A floating bar's islands along it, from its joined groups
  // (mergeGroups): each grown by `gap` (its widgets' room to the island's
  // ends) within the limits, any that then overlap drawn as one. With
  // `whole`, one island from limit to limit. Shaped like pills ({ start,
  // length, startJoined, endJoined }; an island joins nothing), so the pill
  // code reads them.
  function islandRects(groups, gap, limitStart, limitEnd, whole) {
    const rect = (start, end) => ({
          "start": start,
          "length": end - start,
          "startJoined": false,
          "endJoined": false
        });
    if (whole)
      return [rect(limitStart, limitEnd)];
    const grown = (groups ?? []).map(span => ({
          "start": Math.max(limitStart, span.start - gap),
          "end": Math.min(limitEnd, span.end + gap)
        })).sort((a, b) => a.start - b.start);
    return root._mergeSpans(grown, 0).map(m => rect(m.start, m.end));
  }

  // The stretches as drawn on `rects` (the pills along a bar `length`
  // long): one per pill reaching past its ends or squared, { index,
  // start, end, startSquare, endSquare, startJoined, endJoined }, the
  // stretches on it combined (stretchOf). One stretched on to an end to
  // join the edge there joins it once it's reached it.
  function shownStretches(rects, stretches, length) {
    const shown = [];
    (rects ?? []).forEach((rect, i) => {
      const target = root.stretchOf(stretches, i);
      if (!target)
        return;
      const start = Math.min(rect.start, target.start), end = Math.max(rect.start + rect.length, target.end);
      if (start >= rect.start && end <= rect.start + rect.length && !target.startSquare && !target.endSquare)
        return;
      shown.push({
        "index": i,
        "start": start,
        "end": end,
        "startSquare": target.startSquare,
        "endSquare": target.endSquare,
        "startJoined": target.startJoined && start <= 0.5,
        "endJoined": target.endJoined && end >= length - 0.5
      });
    });
    return shown;
  }

  // The pill a stretch stands on, as an index into `rects` (the pills
  // now): its `index`, unless it carries its pill at rest (`pill`, {
  // start, length }) and that's no longer there, where an end reach's stub
  // came or went before the stretch was sent again; then the pill over
  // where that one was, or -1.
  function pillIndex(rects, stretch) {
    const i = stretch.index;
    const pill = stretch.pill;
    const at = (rects ?? [])[i];
    if (!pill || at && Math.abs(at.start - pill.start) <= 0.5 && Math.abs(at.length - pill.length) <= 0.5)
      return at ? i : -1;
    const mid = pill.start + pill.length / 2;
    return (rects ?? []).findIndex(r => r.start <= mid && mid <= r.start + r.length);
  }

  // `stretches` on the pills they stand on now (pillIndex), any whose
  // pill has gone left out
  function onPills(rects, stretches) {
    return (stretches ?? []).map(st => {
      const i = root.pillIndex(rects, st);
      if (i === st.index)
        return st;
      if (i < 0)
        return null;
      return Object.assign({}, st, {
        "index": i
      });
    }).filter(st => st !== null);
  }

  // The stretches on pill `index` (each { index, start, end, startSquare,
  // endSquare, startJoined, endJoined }: one per surface standing on it) as
  // one, or null. An end is squared (or joins the perpendicular edge) when
  // a stretch reaching furthest that way does (any of them, on a tie).
  function stretchOf(stretches, index) {
    const on = (stretches ?? []).filter(s => s?.index === index);
    if (on.length === 0)
      return null;
    const start = Math.min(...on.map(s => s.start));
    const end = Math.max(...on.map(s => s.end));
    return {
      "index": index,
      "start": start,
      "end": end,
      "startSquare": on.some(s => s.start === start && (s.startSquare ?? false)),
      "endSquare": on.some(s => s.end === end && (s.endSquare ?? false)),
      "startJoined": on.some(s => s.start === start && (s.startJoined ?? false)),
      "endJoined": on.some(s => s.end === end && (s.endJoined ?? false))
    };
  }

  // The islands (or pills) as drawn: `stretches` (see stretchOf) grow
  // them to carry the surfaces open on them, each then joining any it
  // comes within `merge` of. { start, length, startJoined, endJoined,
  // startSquare, endSquare }: a squared end has its inner corner square,
  // where a popout runs flush into it; a joined one (a pill's) meets the
  // perpendicular edge, as does a pill stretched on to it to join it
  // (the stretch's startJoined/endJoined). A stretch may reach past the pills
  // before or after its own, so they're merged in order of where they start.
  function stretchIslands(rects, stretches, merge) {
    const spans = rects.map((r, i) => {
      const stretch = root.stretchOf(stretches, i);
      const end = r.start + r.length;
      return {
        "start": Math.min(r.start, stretch?.start ?? r.start),
        "end": Math.max(end, stretch?.end ?? end),
        "startJoined": (r.startJoined ?? false) || (stretch?.startJoined ?? false),
        "endJoined": (r.endJoined ?? false) || (stretch?.endJoined ?? false),
        "startSquare": stretch?.startSquare ?? false,
        "endSquare": stretch?.endSquare ?? false
      };
    }).sort((a, b) => a.start - b.start);
    return root._mergeSpans(spans, merge).map(m => ({
          "start": m.start,
          "length": m.end - m.start,
          "startJoined": m.startJoined ?? false,
          "endJoined": m.endJoined ?? false,
          "startSquare": m.startSquare ?? false,
          "endSquare": m.endSquare ?? false
        }));
  }

  // Pills asked to reach an end of the bar, by surfaces joining them there
  // from the perpendicular edge (a pill bar meeting this one at a corner, a
  // popout whose side runs along this bar): `requests` [{ atStart, to,
  // straight }] each want a pill running from that end to `to`, joined to
  // the edge there (straight: flush off it, with no fillet into it, the
  // surface joining it drawing the corner instead). The end pill is
  // stretched there when it joins that end or comes within `merge` of
  // `to`; otherwise a pill up to `stub` long (no further than `to`, so it
  // grows from the corner with a request following a surface sliding
  // out) is added at the end and stretched. A request reaching nowhere
  // past the end asks nothing. `square`: the pill's corner at `to` is
  // square, where a surface's wall runs straight into it (when that
  // request reaches furthest).
  // -> { rects (pills with any stubs, in order), stretches (as stretchOf
  // takes them, indices into rects), straightStart, straightEnd }.
  function endReaches(rects, requests, length, merge, stub) {
    const out = rects.slice();
    const stretches = [];
    const at = atStart => (requests ?? []).filter(r => r && r.atStart === atStart && (atStart ? r.to > 0.5 : r.to < length - 0.5));
    const starts = at(true), ends = at(false);
    if (starts.length > 0) {
      const to = Math.max(...starts.map(r => r.to));
      const first = out[0];
      if (!first || !first.startJoined && first.start > to + merge)
        out.unshift({
          "start": 0,
          "length": Math.min(stub, length, to),
          "startJoined": true,
          "endJoined": false
        });
    }
    if (ends.length > 0) {
      const to = Math.min(...ends.map(r => r.to));
      const last = out[out.length - 1];
      if (!last || !last.endJoined && last.start + last.length < to - merge)
        out.push({
          "start": Math.max(0, length - stub, to),
          "length": Math.min(stub, length, length - to),
          "startJoined": false,
          "endJoined": true
        });
    }
    if (starts.length > 0) {
      const first = out[0];
      const end = Math.max(first.start + first.length, Math.max(...starts.map(r => r.to)));
      stretches.push({
        "index": 0,
        "start": 0,
        "end": end,
        "startJoined": true,
        "endSquare": starts.some(r => (r.square ?? false) && r.to >= end - 0.5)
      });
    }
    if (ends.length > 0) {
      const last = out[out.length - 1];
      const start = Math.min(last.start, Math.min(...ends.map(r => r.to)));
      stretches.push({
        "index": out.length - 1,
        "start": start,
        "end": length,
        "endJoined": true,
        "startSquare": ends.some(r => (r.square ?? false) && r.to <= start + 0.5)
      });
    }
    return {
      "rects": out,
      "stretches": stretches,
      "straightStart": starts.some(r => r.straight ?? false),
      "straightEnd": ends.some(r => r.straight ?? false)
    };
  }

  // Sorted { start, end, ... } spans with those at most `merge` apart
  // joined, each keeping the flags of the span its ends came from
  function _mergeSpans(spans, merge) {
    const merged = [];
    spans.forEach(span => {
      const last = merged[merged.length - 1];
      if (!last || span.start - last.end > merge) {
        merged.push(Object.assign({}, span));
      } else if (span.end > last.end) {
        last.end = span.end;
        last.endSquare = span.endSquare;
        last.endJoined = span.endJoined;
      }
    });
    return merged;
  }
}
