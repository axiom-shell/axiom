pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.core
import qs.services.compositor
import qs.services.ui
import qs.components.methods
import qs.components.methods.windowrules
import qs.components.reusable
import qs.components.views.base

// The body of Settings › Window rules (SettingsDetail hosts it): the rules as
// square tiles drawn by RuleSchematic, "Your rules" in priority order (dragged
// to reorder, the higher one wins) and the built-in switches as tiles that
// toggle on click. A rule opens in an ExpandFrame popup grown from its tile
// over the dimmed grid, the games switch's fields in one too. The toolbar's
// search filters the tiles, with Apply to open windows and New rule beside it.
// Edits go through WindowRulesManager.editor's draft and reach the compositor
// when saved.
FocusScope {
  id: root

  readonly property var editor: WindowRulesManager.editor
  readonly property var page: SettingsManager.page

  // This screen's card grid (OverlayGrid): read for `windowed` and `screen`
  property var grid

  // The contract's input, unread here
  property bool settingsLinks: true

  readonly property bool dirty: root.editor.isDirty

  // The body takes the toolbar's search (SettingsDetail's body contract)
  readonly property string searchPlaceholder: I18n.tr("Search rules")
  property string searchText: ""
  property Component toolbarTrailing: Component {
    RowLayout {
      spacing: Widget.spacing

      // Applies the saved rules, so it waits for the draft to be saved. The
      // button stays hoverable while it waits, to say why
      StyledTextButton {
        implicitHeight: Widget.height
        opacity: root._canApply ? 1 : Style.opacityDisabled
        iconText: "select_window"
        text: I18n.tr("Apply to open windows")
        tooltipText: root.dirty ? I18n.tr("Save your changes first.") : I18n.tr("Moves the open windows as your saved rules say.")
        onClicked: root._applyNow("")
      }

      StyledTextButton {
        id: newRuleButton
        kind: "primary"
        implicitHeight: Widget.height
        iconText: "arrow_drop_down"
        iconAfter: true
        text: I18n.tr("New rule")
        onClicked: root._openNewMenu(newRuleButton)
      }
    }
  }

  // The rules and built-ins as the tiles are filtered
  readonly property var _entries: root.editor.rules.map(rule => ({
        "id": "rule:" + rule.id,
        "title": rule.name || rule.id
      })).concat(root._switchKeys.map(key => ({
        "id": "builtin:" + key,
        "title": I18n.tr(root.editor.switchField(key).title)
      })))
  readonly property var _definition: ConfigManager.configSchema.definitions.WindowRule
  readonly property var _switchesSchema: ConfigManager.configSchema.properties.WindowRules.properties.switches
  // The built-in switches as tiles: each boolean, and the games switch where the compositor has named special workspaces
  readonly property var _switchKeys: Object.keys(root._switchesSchema.properties).filter(key => root._switchesSchema.properties[key].type === "boolean").concat(CompositorManager.supports.namedSpecial ? ["gamesSpecial"] : [])
  // The screen drawn in each tile: the overlay's, so a rule's pixel size reads true
  readonly property var _screenSize: root.grid?.screen ? ({
      "width": root.grid.screen.width,
      "height": root.grid.screen.height
    }) : WindowRuleSchematic.fallbackScreen
  readonly property bool _canApply: WindowRulesManager.state?.running === true && !root.dirty

  // The popup body showing ("rule" or "switches"), kept through the shrink
  property string _shownKey: ""
  // The editor calls Remove and Discard wait with until the popup has shrunk
  property var _afterCloseQueue: []
  property Item _newButton: null

  function save() {
    root.editor.save();
  }

  function reset() {
    root._afterClose(() => root.editor.reset());
  }

  // Runs done once the popup has shrunk (at once if none shows): Remove and
  // Discard change what the shrinking popup shows (as LauncherManager.afterClose).
  // Dropped if the popup grows again first
  function _afterClose(done) {
    if (!frame.visible) {
      done();
      return;
    }
    root._afterCloseQueue = root._afterCloseQueue.concat([done]);
    frame.collapse();
  }

  function _ruleEffects(rule) {
    return WindowRuleSchematic.effectsOn(rule, root._definition, SettingsManager.showIfValue);
  }

  function _captionOf(effects) {
    return WindowRuleSchematic.captionText(effects, root._definition, (text, ...args) => I18n.tr(text, ...args));
  }

  // Turns a switch on or off; the games switch opens its popup when turned on
  // with no special workspace picked, and closes it when turned off
  function _toggleSwitch(key) {
    const on = root.editor.switchEnabled(key);
    root.editor.setSwitchEnabled(key, !on);
    if (key !== "gamesSpecial")
      return;
    if (on)
      frame.collapse();
    else if ((root.editor.switches.gamesSpecial?.special?.id ?? "") === "")
      root.page.openInspector("switches");
  }

  function _applyNow(ruleId) {
    if (root._canApply)
      WindowRulesManager.applyNow(ruleId);
  }

  function _ruleIndex(id) {
    return root.editor.rules.findIndex(rule => "rule:" + rule.id === id);
  }

  // What a tile's drawing is given: the effects and the emblem (null while a built-in's rule isn't known)
  function _sketchOf(id) {
    const rule = id.startsWith("rule:") ? root.editor.rules[root._ruleIndex(id)] : root.editor.builtinRules[id.slice(8)];
    const effects = rule ? root._ruleEffects(rule) : null;
    return {
      "effects": effects,
      "emblem": rule ? WindowRuleSchematic.emblem(effects, rule.icon ?? "", root._definition, (text, ...args) => I18n.tr(text, ...args)) : null
    };
  }

  function _ruleEntry(id) {
    const index = root._ruleIndex(id);
    const rule = root.editor.rules[index];
    if (!rule)
      return null;
    const problems = WindowRuleIssues.of(root.editor.report, rule.id).length;
    const open = root.editor.openCount(index);
    return {
      "id": id,
      "title": rule.name || rule.id,
      "description": root._captionOf(root._ruleEffects(rule)),
      "section": "rules",
      "tag": problems > 0 ? I18n.tr("{0} problems", problems) : open > 0 ? I18n.tr("{0} open", open) : "",
      "tagTone": problems > 0 ? "error" : "neutral",
      "marked": root.editor.changed(index),
      "selected": root.page.inspector === "rule" && root.editor.selectedIndex === index,
      "dimmed": rule.enabled === false,
      "menuItems": [
        {
          "id": "edit",
          "icon": "edit",
          "text": I18n.tr("Edit")
        },
        {
          "id": "toggle",
          "icon": rule.enabled === false ? "toggle_on" : "toggle_off",
          "text": rule.enabled === false ? I18n.tr("Turn on") : I18n.tr("Turn off")
        },
        {
          "id": "apply",
          "icon": "select_window",
          "text": I18n.tr("Apply to open windows"),
          "enabled": root._canApply && rule.enabled !== false
        },
        {
          "id": "copy",
          "icon": "content_copy",
          "text": I18n.tr("Copy this rule")
        },
        {
          "id": "remove",
          "icon": "delete",
          "text": I18n.tr("Remove this rule"),
          "danger": true
        }
      ]
    };
  }

  function _builtinEntry(id) {
    const key = id.slice(8);
    const field = root.editor.switchField(key);
    const rule = root.editor.builtinRules[key];
    const on = root.editor.switchEnabled(key);
    const problems = key === "gamesSpecial" ? WindowRuleIssues.of(root.editor.report, "").length : 0;
    return {
      "id": id,
      "title": I18n.tr(field.title),
      "description": rule ? root._captionOf(root._ruleEffects(rule)) : "",
      "section": "builtin",
      "tag": problems > 0 ? I18n.tr("{0} problems", problems) : "",
      "tagTone": "error",
      "marked": false,
      "tooltip": I18n.tr(field.description),
      "dimmed": !on,
      "menuItems": [
        {
          "id": "toggle",
          "icon": on ? "toggle_off" : "toggle_on",
          "text": on ? I18n.tr("Turn off") : I18n.tr("Turn on")
        },
        {
          "id": "own",
          "icon": "content_copy",
          "text": I18n.tr("Make my own")
        }
      ].concat(key === "gamesSpecial" && on ? [
        {
          "id": "choose",
          "icon": "star",
          "text": I18n.tr("Choose special workspace…")
        }
      ] : [])
    };
  }

  function _openNewMenu(button) {
    root._newButton = button;
    newMenu.openAt(button, 0, button.height);
  }

  // Opens, swaps or closes the popup from the inspector's key. A request
  // while it is shown only moves where it shrinks to: open() is never called
  // on a shown frame
  function _sync() {
    const key = root.page.inspector;
    if (key === "rule" && root.editor.selectedId === "") {
      root.page.closeInspector();
      return;
    }
    if (key === "rule" || key === "switches") {
      root._shownKey = key;
      const from = home.rectOf(key === "rule" ? "rule:" + root.editor.selectedId : "builtin:gamesSpecial");
      if (frame.shown) {
        frame.from = from.length > 0 ? from : null;
        return;
      }
      root.forceActiveFocus();
      frame.open(from.length > 0 ? from : null);
    } else if (frame.shown) {
      frame.collapse();
    }
  }

  Component.onCompleted: {
    root.editor.ensureLoaded();
    root.editor.acquire(root);
    root._sync();
  }
  Component.onDestruction: root.editor.release(root)

  Connections {
    target: root.page
    function onInspectorChanged() {
      root._sync();
    }
  }

  Connections {
    target: root.editor
    function onSelectedIdChanged() {
      root._sync();
    }
  }

  // The grid, dimmed and out of reach under the popup
  Item {
    anchors.fill: parent
    enabled: !frame.visible
    opacity: frame.shown ? Style.opacityDisabled : 1

    Glide on opacity {
      duration: Appearance.animNormal
    }

    EntryHome {
      id: home
      objectName: "home"
      anchors.fill: parent
      searchable: false
      scrollKey: "WindowRules/home"
      total: root._entries.length
      ids: LibraryOrder.filtered(root._entries, root.searchText, entry => entry.title, () => "").map(entry => entry.id)
      entryAt: id => id.startsWith("rule:") ? root._ruleEntry(id) : root._builtinEntry(id)
      sections: [
        {
          "id": "rules",
          "title": I18n.tr("Your rules"),
          "open": EditsManager.layoutSectionOpen("windowrules:rules"),
          "look": "preview",
          "reorderable": true,
          "emptyText": I18n.tr("No rules yet."),
          "hint": root.searchText === "" ? I18n.tr("Drag to order: when two rules set the same thing, the higher one wins.") : ""
        },
        {
          "id": "builtin",
          "title": I18n.tr(root._switchesSchema.title),
          "open": EditsManager.layoutSectionOpen("windowrules:builtin"),
          "look": "preview",
          "hint": I18n.tr(root._switchesSchema.description)
        }
      ]
      onSectionToggled: (id, open) => EditsManager.setLayoutSectionOpen("windowrules:" + id, open)
      preview: Component {
        Item {
          id: sketch

          required property string entryId
          readonly property var shown: root._sketchOf(sketch.entryId)

          // Never reaches the tile: it takes the click
          enabled: false

          RuleSchematic {
            anchors.fill: parent
            effects: sketch.shown.effects
            emblem: sketch.shown.emblem
            screenSize: root._screenSize
          }
        }
      }

      reorderable: root.searchText === ""
      onMoveRequested: (id, toIndex) => root.editor.move(root._ruleIndex(id), toIndex)

      onOpenRequested: id => {
        if (id.startsWith("rule:"))
          root.editor.editRule(root._ruleIndex(id));
        else
          root._toggleSwitch(id.slice(8));
      }
      onMenuTriggered: (id, item) => {
        const index = root._ruleIndex(id);
        const key = id.slice(8);
        if (item === "edit")
          root.editor.editRule(index);
        else if (item === "apply")
          root._applyNow(root.editor.rules[index].id);
        else if (item === "copy")
          root.editor.duplicate(index);
        else if (item === "remove")
          root.editor.remove(index);
        else if (item === "own")
          root.editor.copySwitch(key);
        else if (item === "choose")
          root.page.openInspector("switches");
        else if (id.startsWith("rule:"))
          root.editor.setEnabled(index, root.editor.rules[index].enabled === false);
        else
          root._toggleSwitch(key);
      }

      emptyIcon: "search_off"
      emptyText: I18n.tr("No matches")
      emptyActionText: I18n.tr("Clear")
      onEmptyTriggered: root.searchText = ""
    }
  }

  // The popup over the grid (ExpandedModule: kept key, Back, Escape)
  ExpandFrame {
    id: frame
    objectName: "frame"
    anchors.fill: parent
    inset: root.grid?.gap ?? Widget.spacing

    Keys.onEscapePressed: frame.collapse()
    // Back, Escape or an outside click shrank it: the inspector follows
    onClosed: {
      root._shownKey = "";
      if (root.page.inspector === "rule" || root.page.inspector === "switches")
        root.page.closeInspector();
      const queued = root._afterCloseQueue;
      root._afterCloseQueue = [];
      queued.forEach(done => done());
    }
    onSettled: root._afterCloseQueue = []

    Loader {
      anchors.fill: parent
      active: frame.visible
      sourceComponent: root._shownKey === "rule" ? ruleBody : root._shownKey === "switches" ? switchesBody : null
    }
  }

  StyledContextMenu {
    id: newMenu

    parent: root
    items: (root.grid?.windowed ?? false ? [] : [
        {
          "id": "focused",
          "icon": "select_window",
          "text": I18n.tr("From the focused window")
        }
      ]).concat([
      {
        "id": "window",
        "icon": "tab",
        "text": I18n.tr("From an open window")
      },
      {
        "id": "app",
        "icon": "apps",
        "text": I18n.tr("For an app")
      },
      {
        "id": "blank",
        "icon": "add",
        "text": I18n.tr("Blank")
      }
    ])
    onTriggered: id => {
      if (id === "focused")
        WindowRulesManager.newFromFocused();
      else if (id === "window")
        pickers.openWindows(root._newButton);
      else if (id === "app")
        pickers.openApps(root._newButton);
      else
        root.editor.add();
    }
  }

  RulePickers {
    id: pickers
    onWindowPicked: id => WindowRulesManager.newFromWindow(id)
    onAppPicked: desktopId => root.editor.addRuleForApp(desktopId)
  }

  Component {
    id: ruleBody

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.space3
      spacing: Widget.spacing

      RowLayout {
        Layout.fillWidth: true
        spacing: Widget.spacing

        FlatIconButton {
          iconText: "arrow_back"
          tooltipText: I18n.tr("Back")
          onClicked: frame.collapse()
        }

        InspectorHeader {
          id: header
          readonly property bool on: root.editor.selected?.enabled !== false
          readonly property int openCount: root.editor.openCount(root.editor.selectedIndex)

          Layout.fillWidth: true
          icon: root.editor.selected?.icon || "select_window"
          title: root.editor.selected?.name || root.editor.selected?.id || ""
          subtitle: openCount > 0 ? I18n.tr("{0} open", openCount) : ""
          canDuplicate: true
          duplicateTooltip: I18n.tr("Copy this rule")
          canRemove: true
          removeTooltip: I18n.tr("Remove this rule")
          onDuplicate: root.editor.duplicate(root.editor.selectedIndex)
          // After the shrink: remove selects a neighbour, which the popup would show while it shrinks
          onRemove: {
            const id = root.editor.selectedId;
            root._afterClose(() => {
              const index = root._ruleIndex("rule:" + id);
              if (index >= 0)
                root.editor.remove(index);
            });
          }

          StyledIconButton {
            kind: header.on ? "primary" : "tonal"
            iconText: header.on ? "toggle_on" : "toggle_off"
            tooltipText: header.on ? I18n.tr("Turn off") : I18n.tr("Turn on")
            onClicked: root.editor.setEnabled(root.editor.selectedIndex, !header.on)
          }
        }
      }

      CardScroll {
        id: ruleScroll
        Layout.fillWidth: true
        Layout.fillHeight: true

        // A ColumnLayout's Repeater re-runs on every draft edit: built once a
        // rule is selected, keyed by it
        KeyedLoader {
          id: inspector
          Layout.fillWidth: true
          Layout.preferredHeight: inspector.childrenRect.height
          key: root.editor.selectedId

          sourceComponent: RuleInspector {
            width: inspector.width
          }
        }

        ScrollMemory {
          flickable: ruleScroll.flickable as Flickable
          key: "WindowRules/" + root.editor.selectedId
        }
      }
    }
  }

  Component {
    id: switchesBody

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: Style.space3
      spacing: Widget.spacing

      RowLayout {
        Layout.fillWidth: true
        spacing: Widget.spacing

        FlatIconButton {
          iconText: "arrow_back"
          tooltipText: I18n.tr("Back")
          onClicked: frame.collapse()
        }

        InspectorHeader {
          id: gamesHeader
          readonly property bool on: root.editor.switchEnabled("gamesSpecial")

          Layout.fillWidth: true
          icon: "star"
          title: I18n.tr(root.editor.switchField("gamesSpecial").title)

          StyledIconButton {
            kind: gamesHeader.on ? "primary" : "tonal"
            iconText: gamesHeader.on ? "toggle_on" : "toggle_off"
            tooltipText: gamesHeader.on ? I18n.tr("Turn off") : I18n.tr("Turn on")
            onClicked: root._toggleSwitch("gamesSpecial")
          }
        }
      }

      CardScroll {
        Layout.fillWidth: true
        Layout.fillHeight: true

        SwitchesGroup {
          Layout.fillWidth: true
        }
      }
    }
  }
}
