import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.chrome

TestCase {
  name: "SurfaceOutline"

  // Radius 28, stroke 2, connector gap 56: a fillet takes 27 along the
  // edge, its arc's run
  function spec(extra) {
    return Object.assign({
      "edge": ScreenEdge.Top,
      "boxAlong": 200,
      "boxDepth": 100,
      "strokeWidth": 2,
      "filletRadius": 28,
      "cornerRadius": 27,
      "connectorGap": 56,
      "startJoined": false,
      "endJoined": false,
      "startFlush": false,
      "endFlush": false,
      "detached": false,
      "detachedOffset": 0,
      "backfill": 0,
      "straight": false,
      "straightJoins": false
    }, extra);
  }

  function test_metrics_attached() {
    const m = SurfaceOutline.metrics(spec({}));
    compare(m.startMargin, 27);
    compare(m.endMargin, 27);
    compare(m.alongLength, 254);
    // A deep box starts on the attach edge
    compare(m.boxStart, 0);
    compare(m.depth, 128);
    compare(m.sideU, 28);
    compare(m.farV, 99);
  }

  // Stroke 1: the margin (26) is whole, where `Ra - half` was 25.5
  function test_metrics_odd_stroke() {
    const m = SurfaceOutline.metrics(spec({
      "strokeWidth": 1,
      "filletRadius": 26,
      "cornerRadius": 25.5,
      "connectorGap": 52
    }));
    compare(m.startMargin, 26);
    compare(m.endMargin, 26);
    compare(m.alongLength, 252);
    compare(m.sideU, 26.5);
    compare(m.farSideU, 225.5);
    compare(SurfaceOutline.metrics(spec({
      "strokeWidth": 1,
      "filletRadius": 26,
      "cornerRadius": 25.5,
      "connectorGap": 52,
      "boxDepth": 30
    })).naturalBoxStart, 23);
  }

  function test_paths_odd_stroke() {
    const s = spec({
      "strokeWidth": 1,
      "filletRadius": 26,
      "cornerRadius": 25.5,
      "connectorGap": 52
    });
    const m = SurfaceOutline.metrics(s);
    verify(SurfaceOutline.strokePath(s, m, 252, 127).trim().startsWith("M 0 0.5 L 0.5 0.5 A 26 26"), SurfaceOutline.strokePath(s, m, 252, 127));
  }

  function test_blur_region_odd_stroke() {
    const s = spec({
      "strokeWidth": 1,
      "filletRadius": 26,
      "cornerRadius": 25.5,
      "connectorGap": 52
    });
    const m = SurfaceOutline.metrics(s);
    const pieces = SurfaceOutline.blurRegion(s, m, 252, 127, 0, 0);
    const c = pieces[1].cuts[0];
    compare([c.x, c.y, c.width, c.height], [-25, 1, 51, 51]);
    compare(pieces[2].cuts[0].x, 226);
  }

  // A fitted fractional fillet (26.2) also gets a whole margin
  function test_blur_region_odd_stroke_fitted() {
    const s = spec({
      "strokeWidth": 1,
      "filletRadius": 28,
      "cornerRadius": 27.5,
      "attachFilletRadius": 26.2
    });
    const m = SurfaceOutline.metrics(s);
    compare(m.startMargin, 26);
    compare(m.sideU, 26.5);
    compare(m.farSideU, 225.5);
    compare(m.alongLength, 252);
    const pieces = SurfaceOutline.blurRegion(s, m, 252, 127, 0, 0);
    const c = pieces[1].cuts[0];
    compare([c.x, c.y, c.width, c.height], [-25, 1, 51, 51]);
    compare(pieces[2].cuts[0].x, 226);
  }

  // The centres a path's arcs may turn about: for each quarter-circle `A`,
  // the two corners of the box its ends span
  function arcCentres(path) {
    const t = path.trim().split(/\s+/);
    const out = [];
    let x = 0, y = 0;
    for (let i = 0; i < t.length; ) {
      if (t[i] === "M" || t[i] === "L") {
        x = Number(t[i + 1]);
        y = Number(t[i + 2]);
        i += 3;
      } else if (t[i] === "A") {
        const x1 = Number(t[i + 6]), y1 = Number(t[i + 7]);
        out.push([[x, y1], [x1, y]]);
        x = x1;
        y = y1;
        i += 8;
      } else {
        i++;
      }
    }
    return out;
  }

  // A fitted fillet (a fractional arc radius, so the arc's centre is off its
  // square's corner by δ > 0) on a vertical edge, where u runs down the
  // item: blurRegion's circle round each fillet's arc is centred on the arc
  // the stroke draws, to the half pixel its pieces are rounded to (the top edge's tests
  // do the same for the horizontal case)
  function test_blur_region_fillet_cuts_centre_on_the_arcs_vertical() {
    for (const edge of [ScreenEdge.Left, ScreenEdge.Right]) {
      const s = spec({
        "edge": edge,
        "strokeWidth": 1,
        "filletRadius": 28,
        "cornerRadius": 27.5,
        "attachFilletRadius": 26.2
      });
      const m = SurfaceOutline.metrics(s);
      verify(m.sideU - 26.2 > 0, "the arc's centre is off the square's corner (δ)");
      const arcs = arcCentres(SurfaceOutline.strokePath(s, m, m.depth, m.alongLength));
      const cuts = SurfaceOutline.blurRegion(s, m, m.depth, m.alongLength, 0, 0).filter(p => p.cuts && p.cuts.length > 0 && p.cuts[0].ellipse).map(p => p.cuts[0]);
      compare(cuts.length, 2, "one circle per fillet, edge " + edge);
      for (const c of cuts) {
        const cx = c.x + c.width / 2, cy = c.y + c.height / 2;
        verify(arcs.some(candidates => candidates.some(a => Math.abs(a[0] - cx) <= 0.5 && Math.abs(a[1] - cy) <= 0.5)), `a circle's centre (${cx}, ${cy}) is no arc's, edge ${edge}: ${JSON.stringify(arcs)}`);
      }
    }
  }

  function test_metrics_shallow_box_pushed_back() {
    // fillet 29 + corner 27 + half 1 - depth 20 = 37, capped at half the gap
    compare(SurfaceOutline.metrics(spec({
      "boxDepth": 20
    })).boxStart, 28);
  }

  function test_metrics_joined_and_sharp() {
    const joined = SurfaceOutline.metrics(spec({
      "startJoined": true
    }));
    compare(joined.startMargin, 0);
    verify(joined.joinFillet);
    compare(joined.depth, 156);
    const sharp = SurfaceOutline.metrics(spec({
      "filletRadius": 0
    }));
    verify(sharp.sharp);
    compare(sharp.startMargin, 0);
    verify(sharp.straightJoins);
  }

  function test_straight_join_per_end() {
    // A pill on a bare edge: straight off the screen edge at its start,
    // a fillet into a solid bar's stroke at its end
    const s = spec({
      "startJoined": true,
      "endJoined": true,
      "straight": true,
      "straightJoins": true,
      "endStraightJoin": false
    });
    const m = SurfaceOutline.metrics(s);
    verify(m.startStraightJoin);
    verify(!m.endStraightJoin);
    verify(!m.straightJoins);
    verify(m.joinFillet, "the end's fillet deepens the surface");
    const fp = SurfaceOutline.footprint(s, m, m.depth, m.alongLength);
    // The box and the end's fillet square only
    compare(fp.length, 2);
    // Both ends straight: no fillet anywhere
    const both = SurfaceOutline.metrics(spec({
      "startJoined": true,
      "endJoined": true,
      "straightJoins": true
    }));
    verify(!both.joinFillet);
  }

  function test_straight_join_runs_through_join_backfill() {
    // A submenu joined straight at its parent's bar side: its far wall
    // runs on through the row it covers past that end (joinBackfill), into
    // the squared pill it meets, rather than stopping a pixel short of it
    const s = spec({
      "startJoined": true,
      "endJoined": true,
      "straightJoins": true,
      "joinBackfill": 1
    });
    const m = SurfaceOutline.metrics(s);
    compare(m.joinThroughStart, 1);
    compare(m.joinThroughEnd, 1);
    // Filleted joins and unjoined ends take none
    const filleted = SurfaceOutline.metrics(spec({
      "startJoined": true,
      "joinBackfill": 1
    }));
    compare(filleted.joinThroughStart, 0);
    compare(filleted.joinThroughEnd, 0);
  }

  function test_with_box_start() {
    const s = spec({});
    const m = SurfaceOutline.withBoxStart(s, SurfaceOutline.metrics(s), 28);
    compare(m.boxStart, 28);
    compare(m.depth, 156);
    compare(m.farV, 127);
    compare(m.naturalBoxStart, 0);
  }

  function test_corners_capped_at_the_box() {
    // A shallow filleted box: the wall runs from the fillet's end (29) to
    // farV 47, so a corner gets 18 of its 27, and the box keeps its size
    const shallow = SurfaceOutline.metrics(spec({
      "boxDepth": 20
    }));
    compare(shallow.startCornerRadius, 18);
    compare(shallow.endCornerRadius, 18);
    compare(shallow.depth, 76);
    // A pill (no fillets) 30 along and 10 deep on the attach edge, radius
    // 20: capped at its depth less half the stroke, then half its length
    const s = spec({
      "boxAlong": 30,
      "boxDepth": 10,
      "cornerRadius": 20,
      "straight": true
    });
    const pill = SurfaceOutline.withBoxStart(s, SurfaceOutline.metrics(s), 0);
    compare(pill.startCornerRadius, 9);
    const along = SurfaceOutline.withBoxStart(s, SurfaceOutline.metrics(s), 20);
    compare(along.endCornerRadius, 14);
    // A box with room keeps its radius
    compare(SurfaceOutline.metrics(spec({})).startCornerRadius, 27);
  }

  function test_fit_radii() {
    // Room for both: unchanged
    compare(SurfaceOutline.fitRadii(60, 28, 27), {
      "fillet": 28,
      "corner": 27
    });
    // 55 in 33: both by 0.6, meeting in one curve
    const fit = SurfaceOutline.fitRadii(33, 28, 27);
    fuzzyCompare(fit.fillet, 16.8, 1e-9);
    fuzzyCompare(fit.corner, 16.2, 1e-9);
    // The ratio holds for unequal radii, and no room is none
    const uneven = SurfaceOutline.fitRadii(10, 30, 10);
    fuzzyCompare(uneven.fillet, 7.5, 1e-9);
    fuzzyCompare(uneven.corner, 2.5, 1e-9);
    compare(SurfaceOutline.fitRadii(-4, 28, 27), {
      "fillet": 0,
      "corner": 0
    });
  }

  function test_attach_fillet_radius_fitted_pill() {
    // A pill 7 deep past a half connector gap (28): room 28 + 7 - 2 = 33,
    // fitted to a fillet of 16.8 and corners of 16.2, which then fit
    // uncapped; a joined end keeps the full fillet
    const fit = SurfaceOutline.fitRadii(33, 28, 27);
    const s = spec({
      "boxDepth": 7,
      "attachFilletRadius": fit.fillet,
      "startCornerRadius": fit.corner,
      "endCornerRadius": fit.corner
    });
    const m = SurfaceOutline.withBoxStart(s, SurfaceOutline.metrics(s), 28);
    compare(m.startMargin, 16);
    fuzzyCompare(m.startCornerRadius, 16.2, 1e-9);
    fuzzyCompare(m.endCornerRadius, 16.2, 1e-9);
    verify(SurfaceOutline.strokePath(s, m, 300, 70).indexOf("A 16.8 16.8") >= 0, "the fillet's arc at the fitted radius");
    const joined = spec({
      "boxDepth": 7,
      "attachFilletRadius": fit.fillet,
      "startJoined": true
    });
    const j = SurfaceOutline.withBoxStart(joined, SurfaceOutline.metrics(joined), 28);
    compare(j.depth, 28 + 7 + 28 + 28, "the join's fillet at the full radius");
    compare(j.endMargin, 16);
    // Without one, the attach fillets are filletRadius's
    const plain = SurfaceOutline.metrics(spec({}));
    compare(plain.startAttachR, 28);
    compare(plain.endAttachR, 28);
  }

  // Each end's own attach fillet: the margin, the path's arc, the footprint
  // square and the blur piece's cut all read it
  function test_per_end_attach_fillet() {
    const s = spec({
      "startAttachFilletRadius": 12,
      "endAttachFilletRadius": 26
    });
    const m = SurfaceOutline.metrics(s);
    compare(m.startMargin, 11);
    compare(m.endMargin, 25);
    compare(m.startAttachR, 12);
    compare(m.endAttachR, 26);
    const path = SurfaceOutline.strokePath(s, m, m.alongLength, m.depth);
    verify(path.indexOf("A 12 12") >= 0, path);
    verify(path.indexOf("A 26 26") >= 0, path);
    const fp = SurfaceOutline.footprint(s, m, m.alongLength, m.depth);
    const squares = fp.filter(r => r.y === 0 && r.height < m.boxStart + s.boxDepth);
    compare(squares.map(r => [r.width, r.height]), [[11, 13], [25, 27]]);
    const blur = SurfaceOutline.blurRegion(s, m, m.alongLength, m.depth, 0, 0);
    const cuts = blur.filter(r => r.cuts && r.cuts.length > 0).map(r => r.cuts[0].width / 2);
    compare(cuts, [11, 25]);
    // An end under half a stroke is sharp on its own
    const sharp = SurfaceOutline.metrics(spec({
      "startAttachFilletRadius": 0
    }));
    verify(!sharp.startFilleted && sharp.endFilleted);
    compare(sharp.startMargin, 0);
    compare(sharp.endMargin, 27);
    // The box's natural start clears the larger filleted end's radius
    const natural = (a, b) => SurfaceOutline.metrics(spec({
        "boxDepth": 40,
        "startAttachFilletRadius": a,
        "endAttachFilletRadius": b
      })).naturalBoxStart;
    compare(natural(12, 26), 15);
    compare(natural(26, 12), 15);
    compare(natural(0, 12), 1);
  }

  function test_to_item_edges() {
    // 100 wide, 50 high; u = 10 along, v = 5 away from the edge
    compare(SurfaceOutline.toItem(ScreenEdge.Top, 100, 50, 0, 10, 5), {
      "x": 10,
      "y": 5
    });
    compare(SurfaceOutline.toItem(ScreenEdge.Bottom, 100, 50, 0, 10, 5), {
      "x": 10,
      "y": 45
    });
    compare(SurfaceOutline.toItem(ScreenEdge.Left, 50, 100, 1, 10, 5), {
      "x": 6,
      "y": 10
    });
    compare(SurfaceOutline.toItem(ScreenEdge.Right, 50, 100, 0, 10, 5), {
      "x": 45,
      "y": 10
    });
  }

  function test_footprint_attached_top() {
    const s = spec({});
    const m = SurfaceOutline.metrics(s);
    // A top box: its alongLength wide, its depth high
    const sz = {
      "width": m.alongLength,
      "height": m.depth
    };
    compare(sz, {
      "width": 254,
      "height": 128
    });
    compare(SurfaceOutline.footprint(s, m, sz.width, sz.height), [
      {
        "x": 27,
        "y": 0,
        "width": 200,
        "height": 100
      },
      {
        "x": 0,
        "y": 0,
        "width": 27,
        "height": 29
      },
      {
        "x": 227,
        "y": 0,
        "width": 27,
        "height": 29
      }
    ]);
  }

  function test_footprint_bottom_is_mirrored() {
    const s = spec({
      "edge": ScreenEdge.Bottom
    });
    const m = SurfaceOutline.metrics(s);
    const fp = SurfaceOutline.footprint(s, m, 254, 128);
    // The box reaches down to the attach edge at the bottom
    compare(fp[0], {
      "x": 27,
      "y": 28,
      "width": 200,
      "height": 100
    });
    compare(fp[1].y, 99);
  }

  function test_footprint_detached_is_the_box() {
    const s = spec({
      "detached": true,
      "detachedOffset": 10
    });
    const m = SurfaceOutline.metrics(s);
    compare(SurfaceOutline.footprint(s, m, 254, 166), [
      {
        "x": 27,
        "y": 38,
        "width": 200,
        "height": 100
      }
    ]);
  }

  function test_footprint_join_and_backfill() {
    const s = spec({
      "endJoined": true,
      "backfill": 1
    });
    const m = SurfaceOutline.metrics(s);
    const fp = SurfaceOutline.footprint(s, m, m.alongLength, m.depth);
    // The box, the start fillet, the joined end's fillet, the backfill row
    compare(fp.length, 4);
    compare(fp[2], {
      "x": 198,
      "y": 100,
      "width": 29,
      "height": 29
    });
    compare(fp[3], {
      "x": 0,
      "y": 0,
      "width": 227,
      "height": 1
    });
  }

  function test_paths() {
    const s = spec({});
    const m = SurfaceOutline.metrics(s);
    compare(SurfaceOutline.fillPath(s, m, 0, 0), "");
    const fill = SurfaceOutline.fillPath(s, m, 254, 128);
    // A filleted end's fill stops a pixel short of the stroke's flat cap
    // (here the fillet's arc reaches the end: it starts and ends on it)
    const v1 = 1 + 28 - Math.sqrt(28 * 28 - 1);
    verify(fill.startsWith("M 1 0 L 1 " + v1 + " A 28 28 0 0 1 28 29 "), fill);
    verify(fill.indexOf("A 28 28 0 0 1 253 " + v1 + " L 253 0 ") >= 0, fill);
    verify(fill.endsWith("Z"));
    // Top edge: the fillet sweeps clockwise; on the bottom edge it flips
    verify(SurfaceOutline.strokePath(s, m, 254, 128).indexOf("A 28 28 0 0 1 28 29") >= 0);
    const b = spec({
      "edge": ScreenEdge.Bottom
    });
    verify(SurfaceOutline.strokePath(b, SurfaceOutline.metrics(b), 254, 128).indexOf("A 28 28 0 0 0 28 99") >= 0);
  }

  function test_join_fill_stops_short_of_stroke_end() {
    // A joined end's fill covers the stroke it meets a pixel short of the
    // fillet's flat cap, its edge leaving the fillet's arc there (never
    // running down beside it to the cap), so it can't show through the
    // cap's soft edge
    const s = spec({
      "startJoined": true,
      "endJoined": true
    });
    const m = SurfaceOutline.metrics(s);
    const w = m.alongLength, h = m.depth, v = m.farV + 28;
    const ju = 1 + 28 - Math.sqrt(28 * 28 - 1);
    const fill = SurfaceOutline.fillPath(s, m, w, h);
    verify(fill.startsWith("M 0 0 L 0 " + (v - 1) + " L " + ju + " " + (v - 1) + " A 28 28 0 0 1 29 " + m.farV + " "), fill);
    verify(fill.indexOf("A 28 28 0 0 1 " + (w - ju) + " " + (v - 1) + " L " + w + " " + (v - 1) + " ") >= 0, fill);
    verify(fill.indexOf(" " + v + " ") < 0, fill);
    // The stroke still runs to the stroke it meets
    verify(SurfaceOutline.strokePath(s, m, w, h).trim().endsWith((w - 1) + " " + v));
  }

  // The blur region: the fill out to the stroke's outer edge, rounded
  // where the outline is, the fillets' circles cut out of their squares
  function test_blur_region_attached_top() {
    const s = spec({});
    const m = SurfaceOutline.metrics(s);
    const pieces = SurfaceOutline.blurRegion(s, m, 254, 128, 0, 0);
    compare(pieces.length, 3);
    const box = pieces[0];
    compare([box.x, box.y, box.width, box.height], [27, 0, 200, 100], "out to the far stroke's outer edge");
    compare([box.topLeft, box.topRight, box.bottomLeft, box.bottomRight], [0, 0, 28, 28], "the far corners, as the stroke's outer edge rounds them");
    const start = pieces[1];
    compare([start.x, start.y, start.width, start.height], [0, 0, 27, 29]);
    compare(start.cuts.length, 1);
    compare([start.cuts[0].x, start.cuts[0].y, start.cuts[0].width, start.cuts[0].height], [-27, 2, 54, 54], "the circle beyond the fillet's arc");
    verify(start.cuts[0].ellipse);
    compare([pieces[2].x, pieces[2].cuts[0].x], [227, 227]);
  }

  function test_blur_region_bottom_is_mirrored() {
    const s = spec({
      "edge": ScreenEdge.Bottom
    });
    const pieces = SurfaceOutline.blurRegion(s, SurfaceOutline.metrics(s), 254, 128, 0, 0);
    const box = pieces[0];
    compare([box.x, box.y, box.width, box.height], [27, 28, 200, 100]);
    compare([box.topLeft, box.topRight, box.bottomLeft, box.bottomRight], [28, 28, 0, 0]);
    compare([pieces[1].y, pieces[1].cuts[0].y], [99, 72]);
  }

  function test_blur_region_left_edge_far_corners_right() {
    const s = spec({
      "edge": ScreenEdge.Left
    });
    const box = SurfaceOutline.blurRegion(s, SurfaceOutline.metrics(s), 128, 254, 0, 0)[0];
    compare([box.x, box.y, box.width, box.height], [0, 27, 100, 200]);
    compare([box.topLeft, box.topRight, box.bottomLeft, box.bottomRight], [0, 28, 0, 28]);
  }

  function test_blur_region_slid_is_cut_to_the_item() {
    const s = spec({});
    const pieces = SurfaceOutline.blurRegion(s, SurfaceOutline.metrics(s), 254, 128, 0, -80);
    compare(pieces.length, 1, "the fillets are behind the edge");
    compare([pieces[0].y, pieces[0].height], [0, 20]);
    compare(pieces[0].bottomLeft, 10, "a corner no bigger than what shows");
  }

  function test_blur_region_joined_and_detached() {
    const joined = spec({
      "startJoined": true,
      "backfill": 3
    });
    const jm = SurfaceOutline.metrics(joined);
    const pieces = SurfaceOutline.blurRegion(joined, jm, jm.alongLength, jm.depth, 0, 0);
    compare([pieces[0].x, pieces[0].bottomLeft, pieces[0].bottomRight], [0, 0, 28], "the joined end runs on, square");
    const fillet = pieces.find(p => p.y === 3 + 99 && p.x === 0);
    verify(fillet !== undefined, JSON.stringify(pieces));
    compare([fillet.width, fillet.height, fillet.cuts[0].x, fillet.cuts[0].y], [29, 28, 2, 103]);
    const detached = spec({
      "detached": true,
      "detachedOffset": 10
    });
    const dm = SurfaceOutline.metrics(detached);
    const size = {
      "width": dm.alongLength,
      "height": dm.depth
    };
    const box = SurfaceOutline.blurRegion(detached, dm, size.width, size.height, 0, 0, {
      "start": 6,
      "end": 0
    });
    compare(box.length, 1);
    const rect = SurfaceOutline.boxRect(detached, dm, size.width, size.height);
    compare([box[0].x, box[0].y, box[0].width, box[0].height], [rect.x, rect.y, rect.width, rect.height]);
    compare([box[0].topLeft, box[0].topRight, box[0].bottomLeft, box[0].bottomRight], [6, 0, 28, 28]);
  }

  function test_place_region() {
    const placed = SurfaceOutline.placeRegion([
      {
        "x": 0.5,
        "y": 0,
        "width": 10,
        "height": 10,
        "topLeft": 8,
        "cuts": [
          {
            "x": 1,
            "y": 1,
            "width": 4,
            "height": 4,
            "ellipse": true
          }
        ]
      }
    ], 100, 50, {
      "x": 100,
      "y": 50,
      "width": 6,
      "height": 100
    });
    compare([placed[0].x, placed[0].y, placed[0].width, placed[0].height, placed[0].topLeft], [100, 50, 6, 10, 3]);
    compare([placed[0].cuts[0].x, placed[0].cuts[0].y], [101, 51]);
    compare(SurfaceOutline.placeRegion([
      {
        "x": 0,
        "y": 0,
        "width": 4,
        "height": 4
      }
    ], 0, 0, {
      "x": 10,
      "y": 10,
      "width": 4,
      "height": 4
    }), [], "nothing past the clip");
  }

  function test_fillet_margin() {
    compare(SurfaceOutline.filletMargin(2, 28), 27);
    // Too tight a radius for a fillet
    compare(SurfaceOutline.filletMargin(2, 0), 0);
    // Rounded up to a whole pixel with an odd stroke
    compare(SurfaceOutline.filletMargin(1, 26), 26);
    compare(SurfaceOutline.filletMargin(3, 10), 9);
    compare(SurfaceOutline.filletMargin(1, 0.4), 0);
  }
}
