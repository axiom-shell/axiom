pragma ComponentBehavior: Bound
import QtQuick
import qs.components.surfaces.osd.engine

// Screenshots on the OSD: a screenshot taken (ScreenshotManager's
// lastShot: not one opened in the annotator, not one taken for a caller),
// only ever its card: the picture in place of the icon, what happened (the
// service's own words, already translated), Copied to the clipboard (unless
// a late save wasn't) and the folder. Its card takes a click: ScreenshotWatch's
// activate opens the picture
OSDSystem {
  model: "event"
  onAdd: "card"

  // I18n.tr("Screenshots")
  exposes: [
    {
      "key": "screenshot",
      "part": "card",
      "icon": "screenshot_monitor",
      "label": "Screenshots"
    }
  ]

  // state: { event (lastShot: { path, title, folder, copied }), seq }
  // I18n.tr("Copied to the clipboard")
  function card(change, state) {
    const e = state.screenshot?.event ?? null;
    if (!e)
      return null;
    return {
      "image": e.path ? "file://" + e.path : "",
      "title": e.title ?? "",
      "role": e.copied === false ? "" : "Copied to the clipboard",
      "detail": e.folder ?? "",
      "clickable": true
    };
  }
}
