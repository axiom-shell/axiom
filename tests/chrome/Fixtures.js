.pragma library
// The chrome golden's inputs (tst_ChromeMatrix): plain data, the axes the
// kit's outline functions are recorded across. A surface is one edge, one
// fillet radius, one stroke, one kind of end (both ends alike) and attached or
// detached; the frame is one corner radius and one stroke over a fixed screen.

var edgeNames = ["top", "right", "bottom", "left"];
// 0 is under half of either stroke (too tight for a fillet); 1 is exactly half
// of stroke 2, the predicate's edge (not too tight); 13 and 26 leave a
// fractional margin under stroke 1 and a whole one under stroke 2 (filletMargin's
// ceil); 50's fillet and far corner together pass the box's depth (100), so
// metrics pushes the box back
var radii = [0, 1, 13, 26, 50];
var strokes = [1, 2];
var detachedStates = [false, true];

// What each kind of end sets on the spec, both ends alike: a `wall` is
// filleted (no flags), a `join` meets another surface's stroke, a `flush` is
// flush with the stroke it attaches to, a `bare` end is the bare screen edge the
// surface runs straight off (`SurfaceContext.endKind`'s `bare`)
var endFlags = {
  "wall": {},
  "join": {
    "startJoined": true,
    "endJoined": true
  },
  "flush": {
    "startFlush": true,
    "endFlush": true
  },
  "bare": {
    "straight": true
  }
};

// The spec of a surface (the kit's header lists its fields); `edge` is a
// ScreenEdge, from the test
function surfaceSpec(input) {
  const { edge, radius, stroke, endName, detached } = input;
  return Object.assign({
    "edge": edge,
    "boxAlong": 200,
    "boxDepth": 100,
    "strokeWidth": stroke,
    "filletRadius": radius,
    // As AttachedSurface.qml:213 builds it: the border radius less half the stroke
    "cornerRadius": Math.max(0, radius - stroke / 2),
    // Appearance.connectorGap: twice the radius
    "connectorGap": 2 * radius,
    "startJoined": false,
    "endJoined": false,
    "startFlush": false,
    "endFlush": false,
    "detached": detached,
    "detachedOffset": 6,
    "backfill": 4,
    "straight": false,
    "straightJoins": false,
    "joinBackfill": 2
  }, endFlags[endName]);
}

// The screen border's frame over a 1920 × 1080 screen with its integrated
// menus' strips on the left and the bottom
function frameSpec(radius, stroke) {
  return {
    "width": 1920,
    "height": 1080,
    "outerLeft": 40,
    "outerTop": 0,
    "outerRight": 0,
    "outerBottom": 30,
    "innerLeft": 44,
    "innerTop": 4,
    "innerRight": 4,
    "innerBottom": 34,
    "innerBorderRadius": radius,
    "strokeWidth": stroke
  };
}

// The slide a surface's blur region is also recorded under: unequal on the two
// axes and of both signs, so a swap or a sign shows, and under the backfill (4)
// so no piece is cut away whole
var slide = { "dx": 3, "dy": -2 };

// The near corners of a detached box: `near` squares one end (0, a submenu
// flush to it: AttachedSurface.qml:225-228) and rounds the other, so a swap shows
var near = { "start": 0, "end": 5 };
