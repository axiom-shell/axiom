pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.ui
import qs.components.methods.bar
import qs.components.reusable
import qs.components.surfaces.bar.look
// Imported (though widgets load by URL) so qs scans what they import and
// the folders whose files see each other (scripts/check_structure.py), and
// its modules' type (BarWidget)
import qs.components.surfaces.bar.widgets.base // qmllint disable unused-imports
import qs.components.surfaces.bar.widgets.Workspaces // qmllint disable unused-imports
import qs.components.hosts.popout

// Hosts one bar module (a BarWidget) and turns its sizing contract into the
// numbers the bar layout works with: its `sizePolicy`, `preferredSize` and
// `minimumSize` (BarWidget.sizePolicy). A type marked `x-elastic` in its
// schema is "elastic" instead: its implicit size capped at preferredSize,
// shrinking towards minimumSize when crowded (BarsConfig.isElastic, the one
// place it's stated). Its priority (when a section can't fit even the
// minimum sizes, the lowest-priority modules are hidden first) is its
// type's (`x-priority`, default 0: `defaultPriority`)
//
// The widget's `layout` config (`layoutOverrides`: priority, and on an
// elastic module minSize and maxSize, its cap) wins over the module's own
// values. The host's main-axis size (`mainSize`) is assigned by
// WidgetGroup; the cross axis is the bar's thickness. Modules must fit
// their content to whatever size they're given and report their natural
// size through implicitWidth/implicitHeight, independent of that size.
//
// A live copy in the bar editor (WidgetGroup.preview) is a host with
// preview: true opens no menu popout; under an
// `Item { enabled: false }` it takes no input, with a barConfig from
// BarEngine.model (its `ends` stubbed) and `window: null`.
Item {
  id: root

  required property var barConfig
  property var window
  property var screen

  // The widget's config ({ type, properties, layout }; `box`: the one item
  // it draws, of a widget drawn one box per item: BarBoxes)
  required property var widget
  readonly property var properties: root.widget.properties ?? {}
  readonly property var layoutOverrides: root.widget.layout ?? {}
  // Its popout's `sizing` (null without one): a PopoutAnchor in the widget
  // finds it by walking up to here and hands it to the popout it opens
  readonly property var popoutSizing: root.properties.popout?.sizing ?? null
  // Its popout's `properties` (its module's options; null without any), which
  // a PopoutAnchor joins with its `fromWidget` as the popout's `properties`
  readonly property var popoutProperties: root.properties.popout?.properties ?? null
  // Where it starts along its bar as laid out (never as it glides), and the
  // bar's length, which the bar's gradient spans: 0 for no gradient (set by
  // WidgetGroup). Its module reads its slice of the gradient from them.
  property real barStart: 0
  property real barLength: 0
  // The bar editor's selected widget: outlined, and its sizing reported
  property bool highlighted: false
  // The widget hovered in the bar editor: outlined as the selected one
  property bool hoverHighlighted: false
  // Outlined for the bar editor: selected or hovered there
  readonly property bool editorOutlined: root.highlighted || root.hoverHighlighted
  // The pointer is over it (its hit area), for the bar editor's chips
  readonly property bool pointerHovered: hitArea.hovered
  // A live copy of a widget in the bar editor (its chips): opens no menu
  // popout. Its host puts it under an `enabled: false` item, so it takes
  // no input either; `window` may be null (no bar window).
  property bool preview: false
  // Its section's name (set by WidgetGroup; "" in a chip's preview) and its
  // place in the section (the Repeater's)
  property string zone: ""
  required property int index

  readonly property bool isVertical: barConfig.vertical

  readonly property BarWidget _item: contentLoader.item as BarWidget
  // What WidgetGroup draws under the module: its colors on this bar
  // (WidgetLook's drawnColors), or null when it has no background
  readonly property bool hasBackground: _item ? _item.hasBackground : false
  readonly property var background: hasBackground ? _item.drawnColors : null
  // It draws its own parts as segments of the bar's run (BarWidget's
  // `segmented`), and its place there (set by WidgetGroup: { sized, drawn,
  // tabLimits }), which its module gets with how far its parts reach past
  // it across (BarWidget.runPlace)
  readonly property bool segments: hasBackground && _item.segmented
  property var runPlace: null
  // Its run place as the module sees it: how far its parts reach past it
  // across, a tab's from the background's near side (in from the outer
  // edge, or the host's) to its far one, moved across by _tabShift
  readonly property var _moduleRun: segments && runPlace ? Object.assign({}, runPlace, {
    "reachNear": _tabShift + _reach.near,
    "reachFar": _reach.far - _tabShift
  }) : null
  // A level filling its background's shape (the module's `backgroundLevel`), -1 none
  readonly property real backgroundLevel: _item ? _item.backgroundLevel : -1
  readonly property color backgroundLevelColor: _item ? _item.backgroundLevelColor : "transparent"
  // A split bar's widget showing its icon part and label apart
  // (IconTextRow.splits): along it, the middle of the gap between them
  // (`at`), and what the icon part holds (`part`), in its own coordinates,
  // and `inner`, the same for the parts after it (BarWidget.innerSplits);
  // null otherwise
  readonly property var split: {
    if (!_item || !_item.splits)
      return null;
    const part = _item.splitPart;
    const shift = isVertical ? contentLoader.y : contentLoader.x;
    return {
      "at": shift + _item.splitAt,
      "part": Qt.rect(contentLoader.x + part.x, contentLoader.y + part.y, part.width, part.height),
      "inner": _item.innerSplits.map(s => ({
            "from": shift + s.from,
            "at": shift + s.at,
            "part": Qt.rect(contentLoader.x + s.part.x, contentLoader.y + s.part.y, s.part.width, s.part.height)
          }))
    };
  }
  // A divider of its own (Separator): the group draws none beside it
  readonly property bool divides: _item ? _item.divides : false
  // Room that takes the free space on its side of the bar (Spacer): it
  // keeps its preferredSize at least (BarSizes.allocate)
  readonly property bool fills: _item ? _item.fills : false
  // Hovered, on a module that shows an outline then (its hoverOutline)
  readonly property bool outlined: _item !== null && _item.hoverOutline && _item.hovered
  // Its content's extent across the bar, in px: the module's
  // `contentDepth` (BarWidget's: from config, never
  // measured from the live item, so it can't feed back into the layout).
  // A module declaring none is taken to fill the bar's thickness. Its
  // caps' room is kept clear of content that tall (BarSizes.insets).
  readonly property real contentDepth: _item ? _item.contentDepth : barConfig.thickness
  // Room along the bar kept clear of its background's caps, at its start
  // and end (set by WidgetGroup): added to its sizes, the module inside
  property real leadInset: 0
  property real trailInset: 0
  // Its background's shape as drawn (BarShapes.segment, set by WidgetGroup),
  // which it's hovered and clicked in: past its caps' insets, back under a
  // powerline neighbour, and not in a slant's or arrow's cut-off corners.
  // Null (no background) leaves the module's own bounds.
  property var hitShape: null
  // How far its background reaches past its outer side as a tab
  // (widgetShape tab, set by WidgetGroup): hovered and clicked out to
  // there, its content centred in the tab
  property real tabReach: 0
  readonly property bool _outerFar: barConfig.right || barConfig.bottom
  // The tab's reach before its near side or past its far one
  // (BarTabs.reachAcross), and the module's shift across to its middle
  readonly property var _reach: BarTabs.reachAcross(tabReach, _outerFar)
  readonly property real _tabShift: BarTabs.tabShift(tabReach, _outerFar)
  // The hit area below, by a name its menu anchor (whose own `hitArea`
  // would shadow the id) can read
  readonly property Item _hitArea: hitArea
  // Rounded up: half a powerline join is fractional, and the allocation
  // floors sizes, which would leave the module under its natural size and
  // elide its label
  readonly property real _insets: naturalSize > 0 ? Math.ceil(leadInset + trailInset) : 0
  readonly property real naturalSize: _item ? Math.ceil(isVertical ? _item.implicitHeight : _item.implicitWidth) : 0
  readonly property string sizePolicy: BarsConfig.isElastic(root.widget.type ?? "") ? "elastic" : _item ? _item.sizePolicy : "content"

  // The module's own sizes, without the insets (the layout adds them from
  // its neighbours)
  readonly property real preferredSize: {
    if (sizePolicy === "fixed")
      return _item ? _item.preferredSize : naturalSize;
    if (sizePolicy === "elastic")
      return Math.min(naturalSize, layoutOverrides?.maxSize ?? (_item && _item.preferredSize >= 0 ? _item.preferredSize : naturalSize));
    return naturalSize;
  }
  readonly property real minimumSize: {
    const min = sizePolicy === "elastic" ? layoutOverrides?.minSize ?? (_item ? _item.minimumSize : undefined) : undefined;
    return min === undefined ? preferredSize : Math.min(min, preferredSize);
  }
  // Its type's own priority (BarsConfig.defaultPriority, the schema's
  // `x-priority`), which the widget's `layout.priority` overrides
  readonly property int defaultPriority: BarsConfig.defaultPriority(root.widget.type ?? "")
  readonly property int priority: layoutOverrides?.priority ?? defaultPriority
  // Its sizing as laid out, for the bar editor's inspector: preferred and
  // minimum without the insets, as layoutMeasure's, and the insets apart
  readonly property var measure: ({
      "policy": root.sizePolicy,
      "size": Math.round(root.shown ? root.mainSize : 0),
      "preferred": Math.round(root.preferredSize),
      "minimum": Math.round(root.minimumSize),
      "priority": root.priority,
      // Its insets, which its maxSize doesn't count
      "insets": Math.round(root._insets)
    })

  // What the bar layout measures of it (ScreenEdgeManager.setMeasure): its
  // sizes without the insets, which the layout adds from its neighbours
  readonly property var layoutMeasure: ({
      "screenName": root.barConfig.screenName,
      "barId": root.barConfig.id,
      "widgetId": root.zone + ":" + (root.widget.configIndex ?? -1) + (root.widget.box ? ":" + root.widget.box : ""),
      "section": root.zone,
      "index": root.index,
      "preferred": root.preferredSize,
      "minimum": root.minimumSize,
      "priority": root.priority,
      "divides": root.divides,
      "fills": root.fills,
      "hasContent": root.naturalSize > 0,
      "hasBackground": root.hasBackground,
      "segments": root.segments,
      "contentDepth": root.contentDepth
    })

  // Its size along the bar, set by WidgetGroup from its section's solve
  required property real mainSize

  // Set by WidgetGroup when the bar is too crowded for this module. It must
  // not become `visible: false`: positioners inside modules (Row/Column)
  // skip invisible children, which would change the size being measured
  // and flip the module between hidden and shown forever.
  property bool shown: true
  opacity: shown ? 1 : 0
  enabled: shown

  implicitWidth: isVertical ? root.barConfig.thickness : preferredSize + _insets
  implicitHeight: isVertical ? preferredSize + _insets : root.barConfig.thickness
  width: isVertical ? root.barConfig.thickness : mainSize
  height: isVertical ? mainSize : root.barConfig.thickness

  // Its place and size as drawn glide to the layout's (x, y and the size
  // above, which its background and the bar's pills follow); the layout
  // itself is measured from the module, never from these, so it can't
  // chase its own animation. Off until first placed, so a new bar (or an
  // editor rebuild) doesn't fly its widgets in from the start.
  // Whether its section's solve result is there (set by WidgetGroup)
  required property bool ready
  FirstPlaced {
    id: placing
    ready: root.ready
  }
  // Set on completion: a delegate's binding sets `widget` during creation
  // and runs onWidgetChanged before it; the module loads once, on completion
  // (docs/dev/qml-pitfalls.md, on<Prop>Changed before onCompleted)
  property bool _completed: false
  // Set first on destruction: the dying host's last changes (its module
  // going, `_item` turning null) must not send its measure again, which
  // dropMeasure has dropped (an owner that never drops stays held)
  property bool _gone: false
  Component.onCompleted: {
    root._completed = true;
    _load();
    root._report();
  }
  Component.onDestruction: {
    root._gone = true;
    ScreenEdgeManager.dropMeasure(root);
  }
  // Not before completion: a change runs during creation, when `preview`
  // (a bar editor chip's) may not be set yet
  function _report() {
    if (root._completed && !root.preview && !root._gone)
      ScreenEdgeManager.setMeasure(root, root.layoutMeasure);
  }
  onLayoutMeasureChanged: root._report()
  readonly property real drawnLength: isVertical ? height : width
  readonly property bool resizing: Math.abs(drawnLength - mainSize) > 0.5

  Glide on opacity {}
  Glide on x {
    enabled: placing.settled
  }
  Glide on y {
    enabled: placing.settled
  }
  Glide on width {
    enabled: placing.settled
  }
  Glide on height {
    enabled: placing.settled
  }

  // The type loaded
  property string _type: ""
  // Created with its inputs already set, so the module's own bindings
  // never see them undefined; bound afterwards so later changes (e.g. edits
  // live in the bar editor) reach it. Its `properties` are handed over
  // from `widget` whole (not `properties`, which may not have caught up):
  // a new type is loaded with its own, so a module never sees another
  // type's (a bar's widgets swapped by a saved config)
  function _load() {
    root._type = root.widget.type ?? "";
    contentLoader.setSource(root._type ? Paths.widgetUrl(root._type) : "", {
      "barConfig": root.barConfig,
      "window": root.window,
      "screen": root.screen,
      "properties": root.widget.properties ?? {},
      "autoColors": root.widget.autoColors ?? {},
      "box": root.widget.box ?? ""
    });
  }
  onWidgetChanged: {
    if (!root._completed)
      return;
    if ((root.widget.type ?? "") !== root._type)
      root._load();
    else if (root._item) {
      root._item.properties = root.widget.properties ?? {};
      root._item.autoColors = root.widget.autoColors ?? {};
      root._item.box = root.widget.box ?? "";
    }
  }

  // Where the module's pointer areas go (BarWidget.hitArea), over the
  // module so nothing in it takes the hover first. It tracks hover itself
  // (a PopoutAnchor given it reads `hovered`): a HoverHandler moved into
  // it after it's made isn't reliably hovered. Nothing under it is hovered,
  // so a module with several anchors (the tray's icons) asks `hovers(item)`.
  Item {
    id: hitArea

    readonly property real back: root.hitShape?.back ?? 0
    readonly property bool hovered: hoverHandler.hovered
    // Whether the pointer over it is over `item`, an item of the module
    function hovers(item: Item): bool {
      return hoverHandler.hovered && item.contains(item.mapFromItem(hitArea, hoverHandler.point.position));
    }
    readonly property QtObject mask: QtObject {
      function contains(point: point): bool {
        // A containmentMask replaces the bounds check: without a shape (a
        // hidden module), its own bounds, or a zero-sized hit area would
        // claim the whole window and take the hover from the modules
        // under it
        const shape = root.hitShape;
        if (!shape)
          return point.x >= 0 && point.y >= 0 && point.x < hitArea.width && point.y < hitArea.height;
        const v = root.isVertical;
        return BarShapes.contains({
          "along": v ? point.y : point.x,
          "acrossAt": v ? point.x : point.y,
          "length": v ? hitArea.height : hitArea.width,
          "depth": v ? hitArea.width : hitArea.height,
          "startCap": shape.shownStart,
          "endCap": shape.endCap
        });
      }
    }

    // Back under the one before, out to a tab's edge
    readonly property var _box: BarShapes.boxRect({
      "rect": {
        "x": 0,
        "y": 0,
        "width": root.width,
        "height": root.height
      },
      "back": back,
      "reachNear": root._reach.near,
      "reachFar": root._reach.far,
      "vertical": root.isVertical
    })

    z: 1
    x: _box.x
    y: _box.y
    width: _box.width
    height: _box.height
    containmentMask: mask

    HoverHandler {
      id: hoverHandler
    }
  }

  // Its menu popout: the edge menu it opens when hovered, as its popout
  // or in place of its own (whose anchor stands down meanwhile). Hovered
  // in the hit area, but over the module itself, not the hit area's reach
  // back under the one before: a menu opened at its widget
  // (PopoutAnchor.screenRect) centres on the module
  PopoutAnchor {
    hitArea: root._hitArea
    menu: MenusConfig.popoutMenuOf(root.properties)
    active: menu !== "" && !root.preview
  }

  // The module at its laid-out size, centred in the size drawn (or at its
  // start, with `pinStart`): it never re-fits (eliding its label)
  // mid-animation, and shows through the drawn size, clipped, while that
  // catches up
  // A module drawing its parts as segments draws them back under a
  // powerline neighbour, a flared tab's fillets past its ends
  // (BarCells.runDraws) and out to a tab's edge: kept while it resizes
  MarginClip {
    anchors.fill: parent
    clipped: root.resizing
    readonly property var _draws: root._moduleRun ? BarCells.runDraws(root.barConfig, root._moduleRun) : null
    // What it draws past its own bounds, as a box round none
    readonly property var _box: BarShapes.boxRect({
      "rect": {
        "x": 0,
        "y": 0,
        "width": 0,
        "height": 0
      },
      "back": _draws?.start ?? 0,
      "reachNear": root.segments ? root._reach.near : 0,
      "reachFar": root.segments ? root._reach.far : 0,
      "vertical": root.isVertical,
      "onward": _draws?.end ?? 0
    })
    leftMargin: -_box.x
    topMargin: -_box.y
    rightMargin: _box.x + _box.width
    bottomMargin: _box.y + _box.height

    Loader {
      id: contentLoader
      readonly property real length: Math.max(0, root.mainSize - root.leadInset - root.trailInset)
      readonly property real start: (root._item && root._item.pinStart ? 0 : Math.round((root.drawnLength - root.mainSize) / 2)) + root.leadInset
      x: root.isVertical ? root._tabShift : start
      y: root.isVertical ? start : root._tabShift
      width: root.isVertical ? root.width : length
      height: root.isVertical ? length : root.height
      onLoaded: {
        const w = item as BarWidget;
        if (!w) {
          console.warn(`BarWidgetHost: ${root._type} isn't a BarWidget`);
          return;
        }
        w.barConfig = Qt.binding(() => root.barConfig);
        w.window = Qt.binding(() => root.window);
        w.screen = Qt.binding(() => root.screen);
        // Where it sits along the bar, for the bar's gradient: its
        // module starts past its lead inset (at rest)
        w.barOffset = Qt.binding(() => root.barStart + root.leadInset);
        w.barLength = Qt.binding(() => root.barLength);
        w.hitArea = Qt.binding(() => root.hitShape ? hitArea : null);
        w.runPlace = Qt.binding(() => root._moduleRun);
      }
    }
  }

  // A module's news (BarWidget.attention) shows its bar while hidden
  // (an auto-hiding bar with revealOnActivity); a preview's goes nowhere
  Connections {
    target: root._item
    enabled: !root.preview
    function onAttention() {
      BarRevealManager.attention(root.barConfig.id);
    }
  }

  // The bar editor's highlight, in its own bounds: a module with a
  // background shows it in its shape (WidgetBackground)
  ShapeOverlay {
    shown: root.editorOutlined && !root.hasBackground
    bar: root.barConfig
    fill: BarPalette.selectionFill(root.barConfig.palette) // style-exempt: the bar's palette (D-24)
    stroke: root.barConfig.palette.highlight
    strokeWidth: BarPalette.selectionStroke // style-exempt: the bar's palette (D-24)
    glides: false
  }
}
