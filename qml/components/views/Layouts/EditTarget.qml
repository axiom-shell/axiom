pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.components.forms
import qs.components.methods

// What the layouts editor edits (OverlayManager.editTarget), as its canvas
// and its sheets show it: PageTarget, MenuTarget and the screen layouts'
// ScreenLayoutTarget (DesktopTarget, LockscreenTarget, GreeterTarget). See
// GridCanvas and TargetSettings for what each field draws.
QtObject {
  id: root

  // The grid being edited
  property var editor: null
  // Its modules, or null when there's nothing to edit (a tool page)
  property var modules: null
  property string icon: "dashboard"
  property string emptyText: ""
  // Drawn around the grid: an edge, a screen box in units and its size in
  // px, a band along the edge, other menus
  property string edge: ""
  property var screenBox: null
  // The frame the canvas fits (GridCanvas.fitBox: a box in grid units), set
  // by each target from what its history began with
  property var fitBox: GridPlacement.flooredBox({
    "cols": 0,
    "rows": 0
  })
  // The surface of the menu box the grid is edited for (GridCanvas.box), or null
  property var box: null
  // The card, gap and content zoom in px where the grid really shows
  // (GridCanvas.realGrid: { unit, gap, zoom }), or null
  property var realGrid: null
  // Reference sizes the canvas outlines (GridCanvas.outlines)
  property var outlines: []
  // The fill `box` is drawn in
  property color boxColor: "transparent"
  // Where the screen is drawn (GridCanvas.backdropBox: a box in grid units),
  // what fills it (a Component) and whether a veil dims it
  property var backdropBox: null
  property Component backdrop: null
  property bool backdropDimmed: true
  property var screenSize: null
  property var barInsets: null
  property real reservedDepth: 0
  property string reservedLabel: ""
  property var ghosts: []
  // Its own `sizing` (Card size, Content size) and what shrinks it
  // ({ screen, scale, capped, card }, card px or null; null for nothing):
  // the lines under its Size rows (sizingNote, moduleSizingNote)
  property var sizing: null
  property var sizingFit: null
  // The host its surface hands its modules (OverlaySlot.host), for the
  // Previews card: the module drawn there as on that surface
  property var moduleHost: ({
      "kind": "overlay"
    })
  // How it fits, under the canvas title
  property string fitText: ""
  property bool fitWarning: false
  // Where to change what the fit line says, beside it (an `x-link`: {
  // setting } or { page }), or null: fitLink puts a SettingsLink beside the
  // fit line (GridCanvas), an outdated login screen's to its settings card,
  // the lock screen's under another locker to `Lockscreen.mode`
  property var fitLink: null
  // Arrows in the menu's settings under Placement (TargetSettings) moving it
  // along its edge (an edge menu's): what they say ("" for no arrows),
  // whether they run up and down, which way they can go, and what they and
  // recentring do
  property string nudgeText: ""
  property bool nudgeVertical: false
  property bool canNudgeBack: false
  property bool canNudgeForward: false
  property bool canCentre: false
  property var nudge: step => {}
  property var centre: () => {}
  // The px its lattice is moved along the edge, how far it can be either
  // way, and setting it
  property int gridOffset: 0
  property int gridOffsetLimit: 0
  property var setGridOffset: px => {}
  // The cells of a menu's lattice along its edge ({ from, to } in units
  // from the grid's origin; null for none): the canvas tints the rest
  property var latticeSpan: null
  // Whether modules can be added (Add module; else the canvas's `emptyText` says why)
  property bool editable: false
  // Show on screen: whether it is offered, why it can't run now ("" when it
  // can), what it does and whether it shows now
  property bool canPreview: false
  property string previewHint: ""
  // The Show on screen tool's tooltip while it can run and is off
  property string previewTooltip: I18n.tr("Show on screen")
  property bool previewing: false
  // Why its settings (the ⚙) can't open now, "" when they can
  property string settingsHint: ""
  // The ⚙'s tooltip and its sheet's title
  property string settingsTitle: I18n.tr("Page settings")

  // Shows it on screen or hides it (a target that can: canPreview)
  function togglePreviewing() {
  }

  // The line under the Size row at `path` of a form
  // (SchemaPropertiesForm.fieldNote; TargetSettings takes this target for
  // it), "" for any other row: under every Size row (a page's, a menu's, a
  // screen layout's) a muted line saying what it comes to, the page's
  // being the monitor that shrinks it most
  function sizingNote(path) {
    return root._sizingNotes.noteFor(path);
  }

  // The "Shrunk to N% to fit screen" clause (SizingNote.shrinkClause)
  function shrinkClause(shrunkTo, screen) {
    return root._sizingNotes.shrinkClause(shrunkTo, screen);
  }

  // The line under a module's own Content size (`contentSize`, a % or
  // null), handed to EditorInspector.moduleNote
  function moduleSizingNote(contentSize) {
    return root._sizingNotes.moduleLine(contentSize);
  }

  readonly property SizingNote _sizingNotes: SizingNote {
    own: root.sizing
    fit: root.sizingFit
  }
}
