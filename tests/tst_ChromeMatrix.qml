import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.chrome
import "chrome/Fixtures.js" as Fixtures
import "chrome/Matrix.js" as Matrix

// Characterization of today's chrome kit: what SurfaceOutline gives
// (`metrics`, `fillPath`, `strokePath`, `blurRegion`) for a surface on each
// edge, over every fillet radius, stroke, kind of end (both ends alike) and
// attached or detached (chrome/Fixtures.js), and what FrameOutline gives
// (`cornerSize`, `innerPath`, `framePath`, `blurRegion`) over the same radii
// and strokes, and once slid and with its near corners set (`blurRegionSlid`).
// The spec is built as AttachedSurface builds it (Fixtures.surfaceSpec). Recorded so the kit's functions can move or change with the
// data held identical. Mixed ends stay pinned by tst_SurfaceOutline's per-end
// cases. The data is recorded by scripts/dev/fixtures.py golden ChromeMatrix
// and never edited by hand.
TestCase {
  id: root

  name: "ChromeMatrix"

  GoldenMatrix {
    id: golden

    testCase: root
  }

  // Every group's cases of the golden: group → key → JSON of what the kit returns
  function groups() {
    const all = {
      "metrics": {},
      "fillPath": {},
      "strokePath": {},
      "blurRegion": {},
      "blurRegionSlid": {},
      "frameCornerSize": {},
      "frameInnerPath": {},
      "frameFramePath": {},
      "frameBlurRegion": {}
    };
    for (const edgeName of Fixtures.edgeNames)
      for (const radius of Fixtures.radii)
        for (const stroke of Fixtures.strokes)
          for (const endName of Object.keys(Fixtures.endFlags))
            for (const detached of Fixtures.detachedStates) {
              const key = `${edgeName}/r${radius}/s${stroke}/${endName}/${detached ? "detached" : "attached"}`;
              const s = Fixtures.surfaceSpec({
                "edge": ScreenEdge.fromName(edgeName),
                "radius": radius,
                "stroke": stroke,
                "endName": endName,
                "detached": detached
              });
              const m = SurfaceOutline.metrics(s);
              // The window's size: its depth across the edge, the surface's length along it
              const vertical = edgeName === "left" || edgeName === "right";
              const w = vertical ? m.depth : m.alongLength;
              const h = vertical ? m.alongLength : m.depth;
              all.metrics[key] = JSON.stringify(m);
              all.fillPath[key] = SurfaceOutline.fillPath(s, m, w, h);
              all.strokePath[key] = SurfaceOutline.strokePath(s, m, w, h);
              all.blurRegion[key] = JSON.stringify(SurfaceOutline.blurRegion(s, m, w, h, 0, 0));
              all.blurRegionSlid[key] = JSON.stringify(SurfaceOutline.blurRegion(s, m, w, h, Fixtures.slide.dx, Fixtures.slide.dy, Fixtures.near));
            }
    for (const radius of Fixtures.radii)
      for (const stroke of Fixtures.strokes) {
        const key = `r${radius}/s${stroke}`;
        const f = Fixtures.frameSpec(radius, stroke);
        all.frameCornerSize[key] = String(FrameOutline.cornerSize(f));
        all.frameInnerPath[key] = FrameOutline.innerPath(f, f.width, f.height);
        all.frameFramePath[key] = FrameOutline.framePath(f, f.width, f.height, false) + " | " + FrameOutline.framePath(f, f.width, f.height, true);
        all.frameBlurRegion[key] = JSON.stringify(FrameOutline.blurRegion(f, f.width, f.height));
      }
    return all;
  }

  function test_matrix() {
    golden.check(root.groups(), Matrix.expected);
  }
}
