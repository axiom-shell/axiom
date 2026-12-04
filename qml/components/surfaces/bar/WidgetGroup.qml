pragma ComponentBehavior: Bound

import QtQuick

import qs.config
import qs.services.ui
import qs.components.methods.bar

// One bar section: a row (or column, on a vertical bar) of BarWidgetHosts
// placed as the bar engine's `solve` laid its section out (`solvedSection`:
// the sizes, offsets, insets and runs by widget index). Each host sends its
// own measure to the engine and never reads its size from the result, so
// this can't feed back into itself.
Item {
  id: root

  required property var barConfig
  property var window
  property var screen
  // The section's key in the bar's `widgets`
  property string zone: ""
  // The section's widgets (BarContainer.widgetModel entries). Modelled by
  // count, so edits to a widget's options reach it in place instead of
  // rebuilding every widget in the section.
  property var widgets: []
  // A live copy in the bar editor (a WidgetChip's one widget): its hosts
  // are previews (BarWidgetHost.preview), never outlined for the editor
  // and reporting no hover to it
  property bool preview: false

  // A powerline's widgets touch (BarEngine.model)
  readonly property int spacing: root.barConfig.groupSpacing

  readonly property bool isVertical: barConfig.vertical

  // Tabs (the look's shape tab): backgrounds reach `tabReach` past the
  // widgets' outer side, out to the edge they hang from, their ends
  // bounded by `tabBounds` (BarTabs.tabLimits; along it, in its own
  // coordinates). Both set by BarContainer.
  property real tabReach: 0
  property var tabBounds: []
  readonly property bool _tabs: root.barConfig.look.shape.name === "tab"
  readonly property real _reach: root._tabs ? root.tabReach : 0
  // A tab's reach across: before the widgets' near side (in from the
  // outer edge) or past their far one (the outer edge past their far side:
  // a bottom or right bar)
  readonly property var _reachAcross: BarTabs.reachAcross(root._reach, root.barConfig.right || root.barConfig.bottom)
  // What bounds a tab drawn from `start` for `length` along the group
  function tabLimitsOf(start, length) {
    return root._tabs ? BarTabs.tabLimits(start, start + length, root.tabBounds) : [null, null];
  }

  // The bar's gradient (its look's `gradient`) runs along the whole
  // bar, `barLength` long (0 with none), each widget showing its slice:
  // where the group starts along the bar as laid out. Laid-out places,
  // never gliding ones, so nothing re-reads them each frame of a glide.
  property real barStart: 0
  property real barLength: 0
  readonly property bool _graded: root.barLength > 0 && root.barConfig.look.gradient !== null

  property var _modules: []

  // This section's entry of the bar's `solve` result (a bar editor chip's:
  // a lone section solved on its own), undefined until the bar is placed
  readonly property var _sectionResult: root.preview ? BarManager.previewLayoutOf(root._modules.map(m => m.layoutMeasure)).sections[0] : ScreenEdgeManager.barResults[root.barConfig.id]?.sections[BarsConfig.sectionNames.indexOf(root.zone)]
  // Its result is there: what its hosts' and its own glides wait for
  readonly property bool ready: root._sectionResult !== undefined
  // A section with nothing placed: every field of a solved section at its
  // zero, so nothing reads undefined before the bar is placed
  readonly property var _emptySection: ({
      "offset": 0,
      "length": 0,
      "mainPos": 0,
      "usedLength": 0,
      "wantedLength": 0,
      "room": 0,
      "hidden": [],
      "crowdedOut": [],
      "sizes": [],
      "offsets": [],
      "visible": [],
      "insets": [],
      "places": [],
      "drawPlaces": [],
      "runs": [],
      "marks": [],
      "fills": [],
      "widgetIds": [],
      "hang": {
        "lead": 0,
        "trail": 0
      },
      "joins": {
        "start": false,
        "end": false,
        "startChain": false,
        "endChain": false
      },
      "rules": {}
    })
  readonly property var solvedSection: root._sectionResult ?? root._emptySection

  // How the widget the bar editor has selected is sized here, else null
  readonly property var selectedMeasure: root._modules.find(m => m.highlighted)?.measure ?? null

  // What of the bar its runs read (its shape, grouping, opaque trait,
  // sizes, and the loose gap a widget with no background keeps in a
  // powerline: BarRuns.context)
  readonly property var _ctx: BarRuns.context(root.barConfig)
  // Any of its widgets has something to show (a bar editor chip's)
  readonly property bool hasContent: root._modules.some(m => m.naturalSize > 0)
  // Where each of its widgets is drawn this frame, `{ start, length }` along
  // the section by its `widget:<id>` key: what the bar's drawing follows
  readonly property var gliding: Object.assign({}, ...root._modules.map(m => ({
        ["widget:" + m.layoutMeasure.widgetId]: {
          "start": root.isVertical ? m.y : m.x,
          "length": m.drawnLength
        }
      })))
  // Its end joins the next section, whose widgets start `endJoinReach` on
  // past its last (set by BarContainer): the separator mark in that gap
  property real endJoinReach: 0

  implicitWidth: isVertical ? root.barConfig.thickness : root.solvedSection.usedLength
  implicitHeight: isVertical ? root.solvedSection.usedLength : root.barConfig.thickness

  // Under its widgets: the merged runs' backgrounds, the separator marks
  // and each widget's background
  WidgetDecorations {
    barConfig: root.barConfig
    ctx: root._ctx
    hosts: root._modules
    count: root.widgets.length
    allocation: root.solvedSection
    runs: root.solvedSection.runs
    places: root.solvedSection.drawPlaces
    marks: root.solvedSection.marks
    spacing: root.spacing
    endChain: root.solvedSection.joins.endChain
    endJoinReach: root.endJoinReach
    reachAcross: root._reachAcross
    tabReach: root._reach
    tabLimitsOf: root.tabLimitsOf
    graded: root._graded
    // Where `along` (in the group, as laid out) sits along the bar (0-1)
    barSpot: along => BarGradient.spot(along, 0, root.barStart, root.barLength)
  }

  Repeater {
    id: repeater
    model: root.widgets.length

    onItemAdded: (index, item) => {
      const modules = root._modules.slice();
      modules.splice(index, 0, item);
      root._modules = modules;
    }
    onItemRemoved: (index, item) => {
      root._modules = root._modules.filter(m => m !== item);
    }

    delegate: BarWidgetHost {
      id: module
      readonly property var modelData: root.widgets[index] ?? {}

      // Clear of its caps; a widget with no background sits loose, and
      // one laying its parts out as segments keeps their room itself
      readonly property var _place: root.solvedSection.places[module.index] ?? null
      leadInset: root.solvedSection.insets[module.index]?.lead ?? 0
      trailInset: root.solvedSection.insets[module.index]?.trail ?? 0
      // Hovered and clicked in its background's shape as drawn
      readonly property var _drawnPlace: root.solvedSection.drawPlaces[module.index] ?? null
      hitShape: module._drawnPlace !== null ? BarRuns.segmentAt(root._ctx, module._drawnPlace) : null
      // Its place in the run, for its parts to take as segments of it:
      // their room from what's shown, their shapes from where they're
      // drawn, a tab's ends bounded as its own background's would be
      // (from where it's laid out, never as it glides). Through a string
      // key, so a neighbour's new size (moving it, the places re-read)
      // rebuilds its parts only when the place changes.
      readonly property string _runKey: module.segments ? JSON.stringify({
        "sized": module._place,
        "drawn": module._drawnPlace,
        "tabLimits": root.tabLimitsOf(module._offset, module.mainSize)
      }) : ""
      runPlace: module._runKey !== "" ? JSON.parse(module._runKey) : null
      // Its tab's reach past its outer side (a tab hangs only from a background)
      tabReach: module.hasBackground ? root._reach : 0

      barConfig: root.barConfig
      barStart: root._graded ? root.barStart + module._offset : 0
      barLength: root._graded ? root.barLength : 0
      widget: module.modelData
      preview: root.preview
      zone: root.zone
      highlighted: !root.preview && BarManager.isSelectedWidget(root.barConfig.sourceId, root.zone, module.modelData.configIndex ?? -1)
      hoverHighlighted: !root.preview && BarManager.isHoveredWidget(root.barConfig.sourceId, root.zone, module.modelData.configIndex ?? -1)
      // The bar editor's chip of the widget under the pointer looks hovered
      onPointerHoveredChanged: if (BarManager.editing && !root.preview)
        BarManager.setBarHover(root.barConfig.sourceId, root.zone, module.modelData.configIndex ?? -1, module.pointerHovered)
      window: root.window
      screen: root.screen

      readonly property real _offset: root.solvedSection.offsets[module.index] ?? 0
      ready: root.solvedSection.sizes[module.index] !== undefined
      mainSize: root.solvedSection.sizes[module.index] ?? 0
      shown: root.solvedSection.visible[module.index] ?? false
      x: root.isVertical ? 0 : module._offset
      y: root.isVertical ? module._offset : 0
    }
  }
}
