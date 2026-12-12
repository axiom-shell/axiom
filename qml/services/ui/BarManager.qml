pragma Singleton
import QtQuick
import qs.config
import qs.components.methods
import qs.components.methods.bar
import qs.services.core
import qs.services.ui

// BarManager holds the bar editor's working copy of the Bars section (its
// `style`, every bar's look unless a bar sets its own, and the bars,
// `items`). Edits
// show live on the running bars (through ConfigManager.previews) as
// they're made; saveChanges() writes them to config.json, resetChanges()
// drops them. The preview is never part of ConfigManager.config, so other
// saves (a theme, the settings page) don't persist unsaved bar edits.
//
// Also keeps the page's own state (selected bar and widget), since the
// page is unloaded `keptFor` after the overlay closes, and, while the page is
// on screen, what the running bars report back about the selected bar.
// The running bars themselves are ScreenEdgeManager's.
//
// Every edit can be undone (`history`: the bars and the selection, taken
// before each edit; edits to one field in a row are one step). The widget
// hovered on the page's board is outlined on the running bars
// (`hoveredWidget`), and the one hovered on a running bar is reported
// back (`barHover`). Field edits join by key (`bar:<bar>:<key>`, `style:...`,
// `widget:<bar>:<zone>:<index>:<field>`, the field the dotted path of the one
// setting an edit changed), so typing or a stepper is one step; an edit that
// changes nothing records nothing, and loading or discarding the draft clears
// the history.
QtObject {
  id: root

  property ConfigDraft _draft: ConfigDraft {
    id: draft
    path: ["Bars"]
    onRefused: root.applyChanges()
  }
  // The bars (Bars.items) in the draft, and as saved
  readonly property var localConfig: draft.local?.items ?? null
  readonly property var savedConfig: draft.saved?.items ?? null
  // The style every bar inherits (Bars.style) in the draft
  readonly property var localStyle: draft.local?.style ?? null
  readonly property alias isDirty: draft.isDirty
  // The layouts editor's drafts' interface (OverlayManager.drafts): a bar has
  // no save blockers
  readonly property var problems: []
  property int selectedBarIndex: 0
  // The widget open in the inspector: { zone, index }, zone "" for none
  property var selectedWidget: ({
      "zone": "",
      "index": -1
    })
  // The board's bottom lane (the bar's last section): where a library click
  // adds while no widget is selected
  readonly property string endZone: BarsConfig.sectionNames[BarsConfig.sectionNames.length - 1]
  // A library click lands right after the selected widget: one is selected
  // (a bar switch clears the selection, so this only guards a stale one)
  readonly property bool addsAfterSelection: root.selectedWidgetConfig() !== null

  // Bar settings' tab (Layout, Surface, Style, Behaviour), kept as
  // the page is rebuilt
  property int panelTab: 0

  function selectPanelTab(index) {
    root.panelTab = index;
  }

  // Shows the bar's settings at a Bar field (`key`, a Bar definition key:
  // a page link's "Layouts:bar:<key>", OverlayManager.followPageLink; ""
  // keeps the tab), on a bar: the first while none is selected
  function showBarField(key) {
    if (root.selectedBar() === null && (root.localConfig?.length ?? 0) > 0)
      root.selectBar(0);
    if (key !== "")
      root.selectPanelTab(BarsConfig.editorTabOf(key));
  }

  // One bar run through the bar model alone in its config, with no gathered
  // state: its record
  function _modelOf(barConfig, env, preview) {
    return BarEngine.model({
      "config": {
        "bars": [barConfig]
      },
      "env": env,
      "state": BarsConfig.emptyModelState(preview)
    }).bars[0];
  }

  // The selected bar as the board's live chips draw its widgets: the
  // draft bar run through the bar model at a fixed thickness, along a top
  // edge (chips are rows) whatever its own, standing alone (no ends meet
  // it)
  readonly property var previewConfig: {
    const bar = root.selectedBar();
    if (!bar)
      return null;
    return root._modelOf(Object.assign({}, bar, {
      "thickness": Math.round(Widget.px(BarsConfig.referenceThickness)),
      "edge": "top"
    }), ScreenEdgeManager.barEnv, true);
  }

  // The selected bar as the running bars would draw it with the live gaps
  // (the bar editor's depth label), or null with none selected
  readonly property var selectedConfig: {
    const bar = root.selectedBar();
    if (!bar)
      return null;
    return root._modelOf(bar, ScreenEdgeManager.barEnv, false);
  }

  // A bar drawn alone with no gaps, as a look sample or the onboarding's
  // kinds show it (BarLookSample, LookPage)
  function sampleOf(barConfig) {
    return root._modelOf(barConfig, BarsConfig.envWithoutGaps(), true);
  }

  // The editor's bar laid out as a chip shows its widgets: `measures` (the
  // chips' `layoutMeasure`s) as one section alone, at their preferred sizes
  // with no bound on its length (BarEngine.solve, a preview): the whole
  // result, the chip reads its `sections[0]`
  function previewLayoutOf(measures) {
    return BarEngine.solve({
      "request": {
        "id": root.previewConfig.id,
        "preview": true,
        "start": 0,
        "length": Infinity,
        "measures": measures.map(m => Object.assign({}, m, {
            "section": "left"
          }))
      },
      "model": {
        "bars": [root.previewConfig]
      },
      "env": ScreenEdgeManager.barEnv,
      "tuning": BarEngine.tuning
    });
  }

  // A widget's settings as the first running bar draws a lone one (its Auto
  // colors picked from that bar's look), for a widget page's previews
  function previewWidgetOf(widget) {
    const barConfig = ScreenEdgeManager.bars[0] ?? null;
    if (!barConfig)
      return widget.properties;
    return BarsConfig.withAutoColors({
      "center": [widget]
    }, barConfig.look).center[0].properties;
  }

  // Undo and redo of the draft's bars, with the selection
  readonly property EditHistory history: EditHistory {
    snapshot: () => ({
          "items": root.localConfig ?? [],
          "bar": root.selectedBarIndex,
          "widget": root.selectedWidget
        })
    restore: snap => root._restore(snap)
  }

  // The widget hovered on the editor's board, in the selected bar:
  // { zone, index }, zone "" for none. The running bars outline it
  readonly property var hoveredWidget: root._hoveredWidget
  property var _hoveredWidget: ({
      "zone": "",
      "index": -1
    })
  // The widget under the pointer on a running bar, while editing:
  // { source (its bar's config id), zone, index }, or null
  readonly property var barHover: root._barHover
  property var _barHover: null

  // A bar's look: its `style`, and its fields in the look groups
  // (`x-group`), not its identity, placement, behaviour or widgets
  readonly property var styleGroups: ["Size", "Surface"]
  readonly property var styleKeys: ["style"].concat(...BarsConfig.fieldGroups.filter(group => root.styleGroups.includes(group.title)).map(group => group.keys))
  // The style copied with copyStyle(): { index, values }, or null. By
  // index, since ids may be empty or shared: kept pointing at its bar as
  // bars are added, moved and removed. Never saved.
  property var copiedStyle: null

  // The bar editor's boards on screen (`watch`/`unwatch`). While there are
  // any, the running bars outline the selected widget and report to `live`
  property OwnerRegistry _watchers: OwnerRegistry {}
  readonly property bool editing: root._watchers.active
  // What each running bar reports while editing, by its id (a bar on every
  // monitor has one per screen): { source (its config entry's id), screen,
  // hidden: { zone: [widget indices hidden for want of room] }, selected:
  // how it sizes the selected widget ({ policy, size, preferred, minimum,
  // priority }), or null }
  readonly property var live: root._live
  property var _live: ({})

  function watch(owner) {
    root._watchers.set(owner, true);
  }

  function unwatch(owner) {
    root._watchers.drop(owner);
    if (!root.editing) {
      root._barHover = null;
      root.setHoveredWidget("", -1);
    }
  }

  function setLive(id, report) {
    if (id && JSON.stringify(root._live[id]) !== JSON.stringify(report))
      root._live = Utils.withEntry(root._live, id, report ?? undefined);
  }

  // Clears a bar's report, unless another bar (on another screen) has
  // taken its id since
  function clearLive(id, screenName) {
    if (root._live[id]?.screen === screenName)
      root._live = Utils.withEntry(root._live, id, undefined);
  }

  // The selected bar's reports, one per screen it's on, by screen name
  function liveReports() {
    const id = selectedBar()?.id;
    return Object.values(root.live).filter(report => report.source === id).sort((a, b) => a.screen.localeCompare(b.screen));
  }

  // Whether a running bar (by its config entry's id) shows the selected
  // widget, while editing
  function isSelectedWidget(source, zone, index) {
    const sel = root.selectedWidget;
    return root.editing && sel.zone === zone && sel.index === index && selectedBar()?.id === source;
  }

  // Whether a running bar shows the widget hovered on the board
  function isHoveredWidget(source, zone, index) {
    const hover = root.hoveredWidget;
    return root.editing && hover.zone === zone && hover.index === index && selectedBar()?.id === source;
  }

  // The board's hovered widget (zone "" for none)
  function setHoveredWidget(zone, index) {
    if (root._hoveredWidget.zone !== zone || root._hoveredWidget.index !== index)
      root._hoveredWidget = {
        "zone": zone,
        "index": index
      };
  }

  // A running bar's widget the pointer entered (`hovered`) or left
  function setBarHover(source, zone, index, hovered) {
    const hover = root._barHover;
    const same = hover !== null && hover.source === source && hover.zone === zone && hover.index === index;
    if (hovered && !same)
      root._barHover = {
        "source": source,
        "zone": zone,
        "index": index
      };
    else if (!hovered && same)
      root._barHover = null;
  }

  // Whether the selected bar's widget is under the pointer on a running bar
  function isBarHovered(zone, index) {
    const hover = root.barHover;
    return root.editing && hover !== null && hover.zone === zone && hover.index === index && hover.source === selectedBar()?.id;
  }

  onSelectedBarIndexChanged: {
    clearSelection();
    setHoveredWidget("", -1);
  }

  function selectBar(index) {
    root.selectedBarIndex = index;
  }

  // Records an undo step before an edit; edits with the same `fieldKey`
  // in a row (typing, a stepper) join one step, "" is a step of its own
  function _record(fieldKey) {
    root.history.record(fieldKey ?? "");
  }

  // Puts a snapshot (history) back: the bars, then the bar and widget
  // selected then
  function _restore(snap) {
    const items = root.localConfig;
    if (!items)
      return;
    items.splice(0, items.length, ...Utils.clone(snap.items));
    root.selectedBarIndex = Math.max(0, Math.min(snap.bar, items.length - 1));
    root.selectedWidget = snap.widget;
    if (!selectedWidgetConfig())
      clearSelection();
    applyChanges();
  }

  // Keeps the selected bar selected where it still exists, by id (a Discard can drop or move the bars before it), and the widget where it still exists; a bar the reload dropped (an unsaved new or duplicated one) closes its detail
  function loadConfig() {
    const id = root.localConfig?.[selectedBarIndex]?.id ?? "";
    draft.load();
    root.history.clear();
    ConfigManager.clearPreview("Bars");
    const kept = id === "" ? -1 : (root.localConfig ?? []).findIndex(bar => bar.id === id);
    if (id !== "" && kept < 0)
      OverlayManager.closeEditedDetail("bar");
    selectedBarIndex = kept >= 0 ? kept : Math.max(0, Math.min(selectedBarIndex, (root.localConfig?.length ?? 1) - 1));
    if (root.copiedStyle && root.copiedStyle.index >= (root.localConfig?.length ?? 0))
      root.copiedStyle = null;
    if (!selectedWidgetConfig())
      clearSelection();
  }

  // Loads the draft unless it holds unsaved edits (the page is rebuilt
  // whenever the overlay reopens)
  function ensureLoaded() {
    if (!draft.isDirty)
      loadConfig();
  }

  // Call after mutating localConfig in place: shows the edit on the
  // running bars while the draft differs from the saved config
  function applyChanges() {
    draft.changed();
    if (draft.isDirty)
      ConfigManager.setPreview("Bars", draft.local);
    else
      ConfigManager.clearPreview("Bars");
  }

  // Whether a bar differs from its saved version (matched by id)
  function barChanged(index) {
    const bar = root.localConfig?.[index];
    const saved = (root.savedConfig ?? []).find(b => b.id === bar?.id);
    return JSON.stringify(bar) !== JSON.stringify(saved);
  }

  // The editor tabs (BarsConfig.editorTabs indices, sorted) holding unsaved
  // edits of the selected bar: its top-level keys but `widgets` that differ
  // from its saved copy (as barChanged compares), by the tab of each key; and
  // every tab with style sections while its `style`, or the shared Bars style
  // those sections edit, differs
  readonly property var changedTabs: {
    const bar = root.localConfig?.[root.selectedBarIndex];
    if (!bar)
      return [];
    const saved = (root.savedConfig ?? []).find(b => b.id === bar.id) ?? ({});
    const tabs = new Set();
    for (const key of Object.keys(bar))
      if (key !== "widgets" && key !== "style" && JSON.stringify(bar[key]) !== JSON.stringify(saved[key]))
        tabs.add(BarsConfig.editorTabOf(key));
    if (JSON.stringify(bar.style) !== JSON.stringify(saved.style) || JSON.stringify(root.localStyle) !== JSON.stringify(draft.saved?.style))
      BarsConfig.editorTabs.forEach((tab, index) => {
        if (tab.styles.length > 0)
          tabs.add(index);
      });
    return Array.from(tabs).sort((a, b) => a - b);
  }

  function selectedBar() {
    return root.localConfig?.[root.selectedBarIndex] || null;
  }

  function _zone(zone) {
    return root._ensureSection(selectedBar(), zone);
  }

  // A bar's section `zone` (made where it's missing), or null for no bar
  function _ensureSection(bar, zone) {
    if (!bar)
      return null;
    if (!bar.widgets)
      bar.widgets = {};
    if (!bar.widgets[zone])
      bar.widgets[zone] = [];
    return bar.widgets[zone];
  }

  // Every widget of a bar, its sections in order
  function _allWidgets(bar) {
    return [].concat(...BarsConfig.sectionNames.map(section => bar?.widgets?.[section] ?? []));
  }

  // -- Bars --

  function addBar() {
    // Every other field comes from the Bar schema's defaults
    const bar = ConfigManager.withDefaults({
      "id": _uniqueId("bar-" + (root.localConfig.length + 1))
    }, "Bar");
    _record();
    root.localConfig.push(bar);
    root.selectedBarIndex = root.localConfig.length - 1;
    applyChanges();
  }

  // An id no bar in the draft has: `base`, else `base-2`, `base-3`, ...
  function _uniqueId(base) {
    return Utils.freeId(base, root.localConfig.map(b => b.id), "-");
  }

  // Inserts a copy after the bar and selects it. A copy of a bar on one
  // monitor moves to the first screen with no bar on that edge yet, so it
  // doesn't sit on the original. Its widgets start unselected, whichever
  // bar was selected before.
  function duplicateBar(index) {
    const bar = root.localConfig?.[index];
    if (!bar)
      return;
    _record();
    const copy = Utils.clone(bar);
    copy.id = _uniqueId(`${bar.id}-copy`);
    if (bar.screen.mode !== "all") {
      const onEdge = root.localConfig.filter(b => b.edge === bar.edge);
      const taken = name => onEdge.some(b => b.screen.mode === "all" || General.screensFor(b.screen).some(s => s.name === name));
      const free = General.outputs.find(s => !taken(s.name));
      if (free)
        copy.screen = {
          "mode": "named",
          "names": [free.name]
        };
    }
    root.localConfig.splice(index + 1, 0, copy);
    _moveCopied(i => i > index ? i + 1 : i);
    root.selectedBarIndex = index + 1;
    // Already index + 1 (a copy of the bar before the selected one), the
    // change handler didn't clear the old bar's widget
    clearSelection();
    applyChanges();
  }

  // The name a bar is listed by: its id, else its place
  function barLabel(index) {
    return root.localConfig?.[index]?.id || I18n.tr("Bar {0}", index + 1);
  }

  // Follows the copied style's bar to its new index (-1: it's gone)
  function _moveCopied(map) {
    if (!root.copiedStyle)
      return;
    const index = map(root.copiedStyle.index);
    root.copiedStyle = index < 0 ? null : {
      "index": index,
      "values": root.copiedStyle.values
    };
  }

  function copyStyle(index) {
    const bar = root.localConfig?.[index];
    if (!bar)
      return;
    root.copiedStyle = {
      "index": index,
      "values": Utils.clone(root.styleKeys.reduce((out, key) => {
        if (key in bar)
          out[key] = bar[key];
        return out;
      }, {}))
    };
  }

  function _pasteStyleOnto(bar) {
    Object.assign(bar, Utils.clone(root.copiedStyle.values));
  }

  function pasteStyle(index) {
    const bar = root.localConfig?.[index];
    if (!bar || !root.copiedStyle)
      return;
    _record();
    _pasteStyleOnto(bar);
    applyChanges();
  }

  function pasteStyleToAll() {
    if (!root.copiedStyle)
      return;
    _record();
    root.localConfig.forEach(bar => _pasteStyleOnto(bar));
    applyChanges();
  }

  // The selection stays on its bar (and widget), unless that's the bar
  // removed: then the one in its place is selected
  function removeBar(index) {
    if (root.localConfig.length <= 1 || !root.localConfig[index])
      return; // never remove the last bar
    _record();
    const selected = root.selectedBarIndex;
    const widget = root.selectedWidget;
    root.localConfig.splice(index, 1);
    _moveCopied(i => i === index ? -1 : i > index ? i - 1 : i);
    if (index === selected) {
      root.selectedBarIndex = Math.min(selected, root.localConfig.length - 1);
      clearSelection();
    } else if (index < selected) {
      root.selectedBarIndex = selected - 1;
      root._selectWidget(widget.zone, widget.index);
    }
    applyChanges();
  }

  // The saved copy of the selected bar (by its id), or null for one not
  // saved yet
  function _savedBar() {
    const id = selectedBar()?.id;
    return (root.savedConfig ?? []).find(b => b.id === id) ?? null;
  }

  // Whether the selected bar's field differs from its saved value (false
  // for a bar not saved yet): the field's change dot
  function barFieldChanged(key) {
    const saved = _savedBar();
    return saved !== null && !Utils.deepEqual(selectedBar()?.[key], saved[key]);
  }

  // Puts the selected bar's field back to its saved value
  function discardBarField(key) {
    const saved = _savedBar();
    if (saved)
      updateBarField(key, Utils.clone(saved[key]));
  }

  function updateBarField(key, value) {
    const bar = selectedBar();
    if (!bar || Utils.deepEqual(bar[key], value))
      return;
    _record(`bar:${root.selectedBarIndex}:${key}`);
    bar[key] = value;
    applyChanges();
  }

  // -- A bar's own style --
  // A bar's `style` holds a BarStyle whose keys it leaves null take the
  // shared one's (Bars.style). The editor switches whole groups
  // (BarsConfig.styleGroups' keys): owned, each key holds a value of the bar's
  // own; not, all are null.

  // Whether the bar at `index` sets any of `keys` itself
  function ownsStyle(index, keys) {
    const style = root.localConfig?.[index]?.style ?? {};
    return keys.some(key => key === "shadow" ? Object.values(style.shadow ?? {}).some(value => value !== null) : (style[key] ?? null) !== null);
  }

  // Whether the bar at `index` sets every one of `keys` (each shadow part)
  function ownsAllStyle(index, keys) {
    const style = root.localConfig?.[index]?.style ?? {};
    return keys.every(key => key === "shadow" ? Object.values(style.shadow ?? {}).every(value => value !== null) : (style[key] ?? null) !== null);
  }

  // Gives the selected bar its own `keys`, starting from what it inherits
  // (a key it already sets keeps its value), or (`owned` false) hands them
  // back to the shared style, as one undo step
  function setStyleOwned(keys, owned) {
    const bar = selectedBar();
    if (!bar)
      return;
    _record();
    const style = bar.style;
    for (const key of keys) {
      if (key === "shadow") {
        const shared = root.localStyle.shadow;
        style.shadow = Object.keys(style.shadow).reduce((out, part) => {
          out[part] = owned ? (style.shadow[part] ?? shared[part]) : null;
          return out;
        }, {});
      } else {
        style[key] = owned ? (style[key] ?? root._inherited(key)) : null;
      }
    }
    applyChanges();
  }

  // One key of the selected bar's own style (`part` of its shadow)
  function updateStyleField(key, value, part) {
    const bar = selectedBar();
    if (!bar)
      return;
    if (Utils.deepEqual(root._styleValue(bar.style, key, part), value))
      return;
    _record(`style:${root.selectedBarIndex}:${key}:${part ?? ""}`);
    if (part)
      bar.style[key][part] = value;
    else
      bar.style[key] = value;
    applyChanges();
  }

  // Whether the selected bar's own style key (`part` of its shadow)
  // differs from its saved value: the field's change dot
  function styleFieldChanged(key, part) {
    const saved = _savedBar();
    return saved !== null && !Utils.deepEqual(root._styleValue(selectedBar()?.style, key, part), root._styleValue(saved.style, key, part));
  }

  // A style's key (`part` of its shadow)
  function _styleValue(style, key, part) {
    return part ? style?.[key]?.[part] : style?.[key];
  }

  // Puts the selected bar's own style key back to its saved value
  function discardStyleField(key, part) {
    const saved = _savedBar();
    if (saved)
      updateStyleField(key, Utils.clone(root._styleValue(saved.style, key, part)), part);
  }

  // What a bar's style key is while it's null: the shared style's, or
  // (null there too) the setting it follows (SettingsManager.inheritedValue)
  function _inherited(key) {
    const shared = root.localStyle[key] ?? null;
    return shared !== null ? shared : SettingsManager.inheritedValue(ConfigManager.configSchema.definitions.BarStyle.properties[key]);
  }

  // -- Widgets --

  // A widget the user selected: the typed text in the selected widget's form commits first, while it is still selected, so it never lands on the next one (as GridEditor.select)
  function selectWidget(zone, index) {
    EditsManager.commitTyping();
    root._selectWidget(zone, index);
  }

  // selectWidget's write, without the commit: the re-selects that follow this service's own edits
  function _selectWidget(zone, index) {
    root.selectedWidget = {
      "zone": zone,
      "index": index
    };
  }

  // Adds a library pick where a click lands: right after the selected widget,
  // else at the end of `endZone`
  function addLibraryWidget(widgetType) {
    const sel = root.selectedWidget;
    if (root.addsAfterSelection)
      root.addWidget(sel.zone, widgetType, sel.index + 1);
    else
      root.addWidget(root.endZone, widgetType);
  }

  function clearSelection() {
    root._selectWidget("", -1);
  }

  function selectedWidgetConfig() {
    const sel = root.selectedWidget;
    return sel.zone === "" ? null : (selectedBar()?.widgets?.[sel.zone]?.[sel.index] ?? null);
  }

  // Inserts a new widget at `index` (the end by default) and selects it;
  // `widgetType` may be a library key (CustomWidgetsConfig.splitKey)
  function addWidget(zone, widgetType, index = -1) {
    // The typed text in the selected widget's form first: the new widget is selected (as selectWidget)
    EditsManager.commitTyping();
    const arr = _zone(zone);
    if (!arr)
      return;
    const at = index < 0 || index > arr.length ? arr.length : index;
    const key = CustomWidgetsConfig.splitKey(widgetType);
    // Properties start at the widget schema's defaults
    const widget = ConfigManager.withDefaults({
      "id": root._widgetId(key.type, selectedBar()),
      "type": key.type
    }, "BarWidget");
    if (key.properties)
      widget.properties = Object.assign({}, widget.properties, key.properties);
    _record();
    arr.splice(at, 0, widget);
    root._selectWidget(zone, at);
    applyChanges();
  }

  // Appends `widget` ({ type, properties }, the rest from the schema's
  // defaults) to bar `barIndex`'s `zone` and selects that bar and widget;
  // for other editors (an edge menu's "Add to a bar")
  function addWidgetTo(barIndex, zone, widget) {
    ensureLoaded();
    const bar = root.localConfig?.[barIndex];
    if (!bar)
      return;
    _record();
    const section = root._ensureSection(bar, zone);
    section.push(ConfigManager.withDefaults(Object.assign({
      "id": root._widgetId(widget.type, bar)
    }, widget), "BarWidget"));
    selectBar(barIndex);
    root._selectWidget(zone, section.length - 1);
    applyChanges();
  }

  function removeWidget(zone, index) {
    // The typed text first, while the widgets are where it was typed (as selectWidget)
    EditsManager.commitTyping();
    const arr = selectedBar()?.widgets?.[zone];
    if (!arr || index < 0 || index >= arr.length)
      return;
    _record();
    arr.splice(index, 1);
    const sel = root.selectedWidget;
    if (sel.zone === zone) {
      if (sel.index === index)
        clearSelection();
      else if (sel.index > index)
        root._selectWidget(sel.zone, sel.index - 1);
    }
    applyChanges();
  }

  function duplicateWidget(zone, index) {
    // The typed text first: the copy is selected and copies it (as selectWidget)
    EditsManager.commitTyping();
    const arr = selectedBar()?.widgets?.[zone];
    if (!arr?.[index])
      return;
    _record();
    const copy = Utils.clone(arr[index]);
    copy.id = root._widgetId(copy.type, selectedBar());
    arr.splice(index + 1, 0, copy);
    root._selectWidget(zone, index + 1);
    applyChanges();
  }

  // Moves a widget to `toIndex` in `toZone`, counted as if it were still in
  // place (so dropping it just after itself leaves it where it is). The
  // selection follows whatever moved.
  function moveWidget(fromZone, fromIndex, toZone, toIndex) {
    // The typed text first, while the widgets are where it was typed (as selectWidget)
    EditsManager.commitTyping();
    const from = selectedBar()?.widgets?.[fromZone];
    const to = _zone(toZone);
    if (!from || !to || fromIndex < 0 || fromIndex >= from.length)
      return;
    let at = Math.max(0, Math.min(toIndex, to.length));
    if (fromZone === toZone && at > fromIndex)
      at--;
    if (fromZone === toZone && at === fromIndex)
      return;
    _record();

    const sel = root.selectedWidget;
    const [item] = from.splice(fromIndex, 1);
    to.splice(at, 0, item);

    if (sel.zone === fromZone && sel.index === fromIndex) {
      root._selectWidget(toZone, at);
    } else if (sel.zone !== "") {
      // Shift a selection the move went past
      let index = sel.index;
      if (sel.zone === fromZone && index > fromIndex)
        index--;
      if (sel.zone === toZone && index >= at)
        index++;
      if (index !== sel.index)
        root._selectWidget(sel.zone, index);
    }
    applyChanges();
  }

  // A new widget's id: unique among every widget of the bar (they move
  // between its sections)
  function _widgetId(type, bar) {
    return Utils.newId(type, root._allWidgets(bar));
  }

  function _widget(zone, index) {
    return selectedBar()?.widgets?.[zone]?.[index] ?? null;
  }

  function updateWidgetProperty(zone, index, key, value) {
    const widget = _widget(zone, index);
    if (!widget)
      return;
    const old = widget.properties?.[key];
    if (Utils.deepEqual(old, value))
      return;
    // A form emits an edit inside the popout as the whole popout: keep what
    // the sizing's link means
    if (key === "popout")
      value = Sizing.editedIn(old, value, ["sizing"]);
    // Undo per setting: an edit that changes one setting inside `key` is
    // keyed by its path, so edits to different settings are separate steps;
    // a list, or several changes (a sizing link flip), keeps `key`
    const ops = ConfigOps.diff({
      [key]: old
    }, {
      [key]: value
    });
    const field = ops.length === 1 ? ops[0].path.join(".") : key;
    _record(`widget:${root.selectedBarIndex}:${zone}:${index}:${field}`);
    if (!widget.properties)
      widget.properties = {};
    widget.properties[key] = value;
    applyChanges();
  }

  function setWidgetVisible(zone, index, visible) {
    const widget = _widget(zone, index);
    if (!widget || (widget.visible !== false) === visible)
      return;
    _record();
    if (visible)
      delete widget.visible;
    else
      widget.visible = false;
    applyChanges();
  }

  // Layout overrides are optional: an empty value removes the override
  function updateWidgetLayout(zone, index, key, value) {
    const widget = _widget(zone, index);
    if (!widget)
      return;
    const layout = Object.assign({}, widget.layout ?? {});
    if (value === undefined || value === null || value === "")
      delete layout[key];
    else
      layout[key] = value;
    if (Utils.deepEqual(layout, widget.layout ?? {}))
      return;
    _record(`layout:${root.selectedBarIndex}:${zone}:${index}:${key}`);
    if (Object.keys(layout).length > 0)
      widget.layout = layout;
    else
      delete widget.layout;
    applyChanges();
  }

  // The saved copy of the selected bar's widget at `zone`/`index` (by its
  // bar's id and its own, in any section), or null for one not saved yet
  function _savedWidget(zone, index) {
    const widget = _widget(zone, index);
    const saved = _savedBar();
    if (!widget || !saved)
      return null;
    return root._allWidgets(saved).find(w => w.id === widget.id) ?? null;
  }

  // Whether a widget's property at `path` (an array of keys) differs from
  // its saved value (false for a widget not saved yet)
  function widgetPropertyChanged(zone, index, path) {
    const saved = _savedWidget(zone, index);
    return saved !== null && !Utils.deepEqual(Utils.valueAt(_widget(zone, index)?.properties, path), Utils.valueAt(saved.properties, path));
  }

  // Puts a widget's property at `path` (an array of keys) back to its saved
  // value, that setting only
  function discardWidgetProperty(zone, index, path) {
    const saved = _savedWidget(zone, index);
    const widget = _widget(zone, index);
    if (!saved || !widget)
      return;
    const key = path[0];
    const savedValue = Utils.valueAt(saved.properties, path);
    const op = savedValue === undefined ? {
      "op": "delete",
      "path": path
    } : {
      "op": "set",
      "path": path,
      "value": Utils.clone(savedValue)
    };
    updateWidgetProperty(zone, index, key, ConfigOps.apply({
      [key]: Utils.clone(widget.properties?.[key])
    }, [op])[key]);
  }

  // A widget's priority: its own (layout.priority), else its type's
  function priorityOf(widget) {
    return widget?.layout?.priority ?? BarsConfig.defaultPriority(widget?.type ?? "");
  }

  // Raises a widget's priority above every other widget's on its bar, so
  // a crowded bar drops it last
  function raiseWidgetPriority(zone, index) {
    const widget = _widget(zone, index);
    if (!widget)
      return;
    const others = root._allWidgets(selectedBar()).filter(w => w !== widget && w.type !== "Spacer");
    const top = Math.max(...others.map(w => root.priorityOf(w)), -100);
    updateWidgetLayout(zone, index, "priority", Math.max(root.priorityOf(widget), Math.min(100, top + 1)));
  }

  // Moves the selected widget to the start or end (`atEnd`) of `zone`
  function moveWidgetTo(zone, atEnd) {
    const sel = root.selectedWidget;
    if (!selectedWidgetConfig())
      return;
    moveWidget(sel.zone, sel.index, zone, atEnd ? (_zone(zone)?.length ?? 0) : 0);
  }

  // Moves the selected widget one place back (`step` -1) or on (1) along
  // the bar: from a section's end into the next section's near end
  function stepWidget(step) {
    const sel = root.selectedWidget;
    const arr = selectedBar()?.widgets?.[sel.zone];
    if (!arr?.[sel.index])
      return;
    const to = sel.index + step;
    if (to >= 0 && to < arr.length) {
      // Counted as if still in place: one past the next is just after it
      moveWidget(sel.zone, sel.index, sel.zone, step > 0 ? to + 1 : to);
      return;
    }
    const zones = BarsConfig.sectionNames;
    const next = zones[zones.indexOf(sel.zone) + step];
    if (next)
      moveWidget(sel.zone, sel.index, next, step > 0 ? 0 : (_zone(next)?.length ?? 0));
  }

  // Appends a copy of the selected widget to the same section of bar
  // `barIndex` (with an id free there); the selection stays
  function copyWidgetToBar(barIndex) {
    const widget = selectedWidgetConfig();
    const bar = root.localConfig?.[barIndex];
    if (!widget || !bar || barIndex === root.selectedBarIndex)
      return;
    _record();
    const zone = root.selectedWidget.zone;
    const copy = Utils.clone(widget);
    copy.id = root._widgetId(copy.type, bar);
    root._ensureSection(bar, zone).push(copy);
    applyChanges();
  }

  // Merged onto the latest real config; stays dirty if rejected
  function saveChanges() {
    if (!draft.save())
      return false;
    ConfigManager.clearPreview("Bars");
    return true;
  }

  // Discard edits: reload from the current config, and the bars with it
  function resetChanges() {
    loadConfig();
  }
}
