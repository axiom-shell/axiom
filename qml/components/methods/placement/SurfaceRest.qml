pragma Singleton
import QtQuick

// One surface at rest on a screen's scene (pure): PlacementEngine.solve's
// stage file. `surfaceRestOf` answers `{ attach, ends, box, rules, problems
// }`. `request` is `{ id, surface, screenName, edgeName, anchor: { kind, at,
// barId }, content, follow, detached }` (`prev` is not read yet): `attach`
// the bar it follows and whether it is detached, `ends` `{ start, end }`
// what each end does, `box` its box along its edge in screen px (null
// without `content`, or while detached), `rules` `{ box }` the rule that
// decided it (SurfaceContext.surfaceAttachOf, surfaceEndsOf, surfaceBoxOf).
// Named from PlacementEngine only.
QtObject {
  id: root

  // One surface at rest: see the purpose comment
  function surfaceRestOf(input, tuning) {
    const {
      request,
      model,
      env
    } = input;
    const attach = SurfaceContext.surfaceAttachOf({
      "request": request,
      "model": model,
      "env": env
    });
    const ends = SurfaceContext.surfaceEndsOf({
      "request": request,
      "model": model,
      "env": env,
      "tuning": tuning,
      "attach": attach
    });
    const box = SurfaceContext.surfaceBoxOf({
      "request": request,
      "model": model,
      "env": env,
      "attach": attach,
      "ends": ends
    });
    return {
      "attach": attach,
      "ends": ends,
      "box": box,
      "rules": {
        "box": box ? "ownZoneExcluded" : null
      },
      "problems": []
    };
  }
}
