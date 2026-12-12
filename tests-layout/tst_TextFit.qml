import QtQuick
import QtQuick.Layouts
import QtTest
import qs.config
import qs.components.methods
import qs.components.reusable
import qs.components.surfaces.osd.design
import qs.services.ui
import qs.components.content.base
import qs.components.content.parts
import qs.components.views.base

// Text fit at every scale, font size, density and width (the layout harness,
// scripts/qml_modules.py --layout): a piece holds its texts, a one-line text
// has one line, a wrapping one is capped, a long unbroken token never leaves
// its box; StyledText is native at rest and distance field under a zoom.
TestCase {
  id: root

  name: "TextFit"
  when: windowShown
  visible: true
  width: 600
  height: 400

  Harness {
    id: harness
  }

  FontMetrics {
    id: fontMetrics

    font.family: Appearance.fontFamily
    font.pixelSize: 14
  }

  Component {
    id: textComp

    StyledText {}
  }

  Component {
    id: menuRowComp

    MenuRow {
      icon: "folder"
    }
  }

  Component {
    id: moduleHeaderComp

    ModuleHeader {
      icon: "hard_drive"
    }
  }

  Component {
    id: moduleHeaderTrailComp

    ModuleHeader {
      readonly property Item button: trailButton
      icon: "wallpaper"

      StyledText {
        Layout.maximumWidth: Widget.textPx(160)
        overflow: "line"
        text: "Generating themes for every wallpaper in the folder"
      }
      StyledIconButton {
        id: trailButton
        iconText: "skip_next"
      }
    }
  }

  Component {
    id: zeroMetricsComp

    TextMetrics {
      text: "0"
      font.family: Appearance.fontFamily
      font.pixelSize: Style.typeHeadline
    }
  }

  Component {
    id: captionMetricsComp

    FontMetrics {
      font.family: Appearance.fontFamily
      font.pixelSize: Style.typeCaption
    }
  }

  Component {
    id: cardHeaderComp

    CardHeader {}
  }

  Component {
    id: emptyStateComp

    EmptyState {
      icon: "inbox"
    }
  }

  Component {
    id: bodyComp

    Item {}
  }

  Component {
    id: comingSoonComp

    ComingSoon {}
  }

  Component {
    id: keyMapComp

    KeyboardMap {}
  }

  Component {
    id: zoomComp

    Item {
      property real contentZoom: 0.9
      property alias text: inner

      StyledText {
        id: inner

        text: "zoomed"
      }
    }
  }

  Component {
    id: toolBarComp

    ToolBar {
      searchable: true
      searchPlaceholder: "Search"
      count: 12
      leading: StyledTextButton {
        text: "Layout"
      }
      trailing: [
        StyledTextButton {
          text: "New layout"
        },
        StyledTextButton {
          text: "Identify"
        }
      ]
    }
  }

  Component {
    id: listSectionComp

    ListSection {
      title: "Your rules"
      count: 3
      hint: "Drag to order: the first match wins"
      collapsible: true
      Item {
        implicitHeight: 10
        Layout.fillWidth: true
      }
    }
  }

  Component {
    id: inspectorHeaderComp

    InspectorHeader {
      icon: "widgets"
      title: "A custom widget"
      subtitle: "/home/user/.config/scripts/a-long-script-name.sh --flag"
      canDuplicate: true
      revertable: true
      canRemove: true
      closable: true
    }
  }

  Component {
    id: plainTabsComp

    StyledTabBar {
      tabs: ["A", "B"]
      currentIndex: 0
    }
  }

  Component {
    id: scrollTabsComp

    StyledTabBar {
      scrollable: true
      tabs: ["Layout", "Surface", "Style", "Behaviour"]
      currentIndex: 0
    }
  }

  Component {
    id: markedTabsComp

    StyledTabBar {
      tabs: ["Layout", "Surface", "Style", "Behaviour"]
      marked: [1]
      currentIndex: 0
    }
  }

  Component {
    id: equalTabsComp

    StyledTabBar {
      tabs: ["My widgets", "Community"]
      currentIndex: 0
    }
  }

  Component {
    id: toolPaneComp

    ToolPane {
      title: "Window rules"
      Rectangle {
        objectName: "paneChild"
        implicitHeight: 40
        Layout.fillWidth: true
      }
    }
  }

  Component {
    id: toolPaneToolbarComp

    ToolPane {
      title: "Keyboard"
      tabModel: ["One", "Two"]
      toolbar: [
        ToolBar {
          objectName: "paneToolbar"
          visible: false
        }
      ]
      Rectangle {
        objectName: "paneChild"
        implicitHeight: 40
        Layout.fillWidth: true
      }
    }
  }

  Component {
    id: toolPaneEmptyComp

    ToolPane {
      title: "Rules"
      emptyKind: "none"
      emptyIcon: "widgets"
      emptyText: "Nothing yet"
      emptyActionText: "Add"
    }
  }

  Component {
    id: toolPanePinnedComp

    ToolPane {
      id: pane
      title: "Pages"
      property int rows: 20
      pinned: [
        Repeater {
          model: pane.rows

          Rectangle {
            implicitHeight: 40
            Layout.fillWidth: true
          }
        }
      ]
      Rectangle {
        objectName: "paneChild"
        implicitHeight: 40
        Layout.fillWidth: true
      }
    }
  }

  Component {
    id: workAreaComp

    WorkArea {
      title: "Canvas"
      showActions: false
      status: [
        StyledText {
          objectName: "statusChild"
          visible: false
          role: "caption"
          text: "Fits"
        }
      ]

      Item {
        objectName: "work"
        anchors.fill: parent
      }
    }
  }

  Component {
    id: workAreaRoomComp

    WorkArea {
      title: "Canvas"
      showActions: false
      statusLines: 1
      status: [
        Item {
          objectName: "buttonRow"
          implicitWidth: 40
          implicitHeight: Widget.height
          visible: false
        }
      ]

      Item {
        objectName: "work"
        anchors.fill: parent
      }
    }
  }

  Component {
    id: richRowComp

    ListEntryRow {
      id: rich

      icon: "folder"
      label: "An entry name long enough that it has to elide before anything else"
      changed: true
      badges: [
        StatusChip {
          text: "One"
        },
        StatusChip {
          text: "Two"
        },
        StatusChip {
          text: "Three"
        }
      ]

      RowAction {
        row: rich
        iconText: "content_copy"
      }
      RowAction {
        row: rich
        iconText: "close"
      }
    }
  }

  Component {
    id: keyRowsComp

    Column {
      id: col

      property alias rowA: rowA
      property alias rowB: rowB
      property alias actionA1: a1
      property alias actionA2: a2
      property alias after: after
      property bool blocked: true
      property int removed: 0
      property int escapesSeen: 0
      property int escapes: 0

      Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape)
          col.escapesSeen++;
      }

      ListEntryRow {
        id: rowA

        width: 300
        escapeClears: true
        label: "A"
        onRemoveRequested: if (!col.blocked)
          col.removed++
        onEscapePressed: col.escapes++

        RowAction {
          id: a1
          row: rowA
          iconText: "content_copy"
        }
        RowAction {
          id: a2
          row: rowA
          iconText: "close"
        }
      }
      ListEntryRow {
        id: rowB

        width: 300
        label: "B"

        RowAction {
          row: rowB
          iconText: "close"
        }
      }
      Rectangle {
        id: after

        width: 10
        height: 10
        activeFocusOnTab: true
      }
    }
  }

  // A row whose `leading` slot holds a switch, then one action, then an item after
  Component {
    id: leadingRowComp

    Column {
      id: col

      property alias row: lrow
      property alias sw: sw
      property alias action: act
      property alias after: after

      ListEntryRow {
        id: lrow

        width: 300
        label: "A"
        leading: [
          StyledSwitch {
            id: sw

            Keys.onTabPressed: lrow._tabFrom(sw, true)
            Keys.onBacktabPressed: lrow._tabFrom(sw, false)
          }
        ]

        RowAction {
          id: act
          row: lrow
          iconText: "close"
        }
      }
      Rectangle {
        id: after

        width: 10
        height: 10
        activeFocusOnTab: true
      }
    }
  }

  // Two sections, each with a header switch and two rows, then an item after
  Component {
    id: twoSectionsComp

    Column {
      id: col

      property alias a2: a2
      property alias b1: b1
      property alias b2: b2

      ListSection {
        title: "A"
        trailing: [
          StyledSwitch {}
        ]
        ListEntryRow {
          width: 300
          label: "A1"
        }
        ListEntryRow {
          id: a2

          width: 300
          label: "A2"
        }
      }
      ListSection {
        title: "B"
        trailing: [
          StyledSwitch {}
        ]
        ListEntryRow {
          id: b1

          width: 300
          label: "B1"
        }
        ListEntryRow {
          id: b2

          width: 300
          label: "B2"
        }
      }
      Rectangle {
        width: 10
        height: 10
        activeFocusOnTab: true
      }
    }
  }

  Component {
    id: groupColumnsComp

    GroupColumns {
      Rectangle {
        objectName: "a"
        implicitHeight: 100
      }
      Rectangle {
        objectName: "b"
        implicitHeight: 200
      }
      Rectangle {
        objectName: "hidden"
        implicitHeight: 150
        visible: false
      }
      Rectangle {
        objectName: "d"
        implicitHeight: 120
      }
    }
  }

  Component {
    id: toggleChipComp

    ToggleChip {
      width: implicitWidth
    }
  }

  // The shape of a bind row: a compact switch and keycaps in `leading`, a
  // subtitle, four quick-reference badges and a ×
  Component {
    id: bindShapedComp

    ListEntryRow {
      id: shaped

      property int keys: 2
      readonly property real keyGroup: Math.max(Widget.textPx(192), Math.round(shaped.width * 0.3))

      height: Widget.height + Widget.padding / 2
      icon: "folder"
      label: "Toggle the launcher"
      subtitle: "Run a command"
      leading: [
        StyledSwitch {
          compact: true
          checked: true
        },
        RowLayout {
          objectName: "keycaps"
          Layout.minimumWidth: shaped.keyGroup
          Layout.preferredWidth: shaped.keyGroup
          Layout.maximumWidth: shaped.keyGroup
          spacing: Widget.spacing / 2
          clip: true

          Repeater {
            model: shaped.keys

            delegate: KeyCap {
              text: "K"
            }
          }

          Item {
            Layout.fillWidth: true
          }
        }
      ]
      badges: [
        TipIcon {
          text: "filter_alt"
          tip: "Only when"
          size: "sm"
        },
        TipIcon {
          text: "repeat"
          tip: "Repeats"
          size: "sm"
        },
        TipIcon {
          text: "lock"
          tip: "Locked"
          size: "sm"
        },
        TipIcon {
          text: "keyboard_capslock"
          tip: "Release"
          size: "sm"
        }
      ]

      RowAction {
        row: shaped
        danger: true
        iconText: "close"
      }
    }
  }

  Component {
    id: plainRowComp

    ListEntryRow {
      height: Widget.height + Widget.padding / 2
      icon: "folder"
      label: "A paused bind"
    }
  }

  Component {
    id: osdCardComp

    OSDCard {
      card: ({
          "icon": "volume_up",
          "title": "Volume",
          "detail": "Speakers",
          "role": "Sound"
        })
    }
  }

  Component {
    id: osdTileComp

    OSDTile {
      width: size
      height: size
    }
  }

  property bool sectionOpen: true

  readonly property var strings: ({
      "en": "Open the settings file",
      "ja": "設定ファイルを開く",
      "enLong": "Open the settings file in the default editor for the current project",
      "token": "a".repeat(40)
    })

  // The first test of the file fails loudly on a runner without the font,
  // instead of every row passing vacuously
  function test_00_font_is_present() {
    harness.configure({});
    verify(fontMetrics.advanceWidth("W") > 0);
    compare(Appearance.fontFamily, "DejaVu Sans Mono");
  }

  function rows() {
    const out = [];
    for (const scale of [75, 100, 150])
      for (const fontSize of [8, 14, 32])
        for (const density of ["compact", "roomy"])
          for (const width of ["narrow", "wide"])
            for (const key of ["en", "ja", "enLong", "token"])
              out.push({
                "tag": `${scale}% font ${fontSize} ${density} ${width} ${key}`,
                "scale": scale,
                "fontSize": fontSize,
                "density": density,
                "width": width,
                "key": key
              });
    return out;
  }

  function test_menu_row_holds_its_text_data() {
    return rows();
  }

  function test_menu_row_holds_its_text(data) {
    harness.configure(data);
    // the row's fixed parts (padding, icon, trailing detail) and then a measure of text
    const fixed = Widget.padding * 2 + Style.iconMd + Widget.spacing * 2 + Widget.textPx(60);
    const row = createTemporaryObject(menuRowComp, root, {
      "text": strings[data.key],
      "trailing": "Ctrl+O",
      "width": fixed + (data.width === "narrow" ? Widget.textPx(140) : Widget.textPx(400))
    });
    waitForRendering(row);
    compare(harness.containedProblems(row), []);
    verify(row.implicitHeight >= Math.ceil(1.5 * Appearance.fontSize), "the row holds a line of its font");
    for (const t of harness.texts(row)) {
      if (t.text === row.text)
        compare(t.lineCount, 1);
    }
  }

  // A module's header: the title elides in its row before the trailing items
  function test_module_header_holds_its_title_data() {
    return rows();
  }

  function test_module_header_holds_its_title(data) {
    harness.configure(data);
    const header = createTemporaryObject(moduleHeaderComp, root, {
      "title": strings[data.key],
      "width": data.width === "narrow" ? Widget.textPx(140) : Widget.textPx(400)
    });
    waitForRendering(header);
    compare(harness.containedProblems(header), []);
    for (const t of harness.texts(header)) {
      if (t.text === header.title)
        compare(t.lineCount, 1);
    }
  }

  function test_module_header_keeps_trailing_items_inside_data() {
    return rows();
  }

  function test_module_header_keeps_trailing_items_inside(data) {
    harness.configure(data);
    const header = createTemporaryObject(moduleHeaderTrailComp, root, {
      "title": strings[data.key],
      "width": Widget.textPx(400)
    });
    waitForRendering(header);
    // the harness has no icon font, so the glyph's name paints as wide text: judge the label, the button's box below
    compare(harness.containedProblems(header).filter(p => !p.startsWith('"skip_next"')), []);
    compare(header.button.width, header.button.size);
    const at = header.button.mapToItem(header, 0, 0);
    verify(at.x + header.button.width <= header.width + 0.5);
  }

  // A panel's header: one line of title, with the Save and Discard buttons
  function test_card_header_holds_its_title_data() {
    return rows();
  }

  function test_card_header_holds_its_title(data) {
    harness.configure(data);
    const header = createTemporaryObject(cardHeaderComp, root, {
      "title": strings[data.key],
      "dirty": true,
      "height": Widget.height * 2,
      // never under what its two icon buttons need (the narrowest a panel is)
      "width": Math.max(data.width === "narrow" ? Widget.textPx(140) : Widget.textPx(400), Widget.height * 4 + Widget.spacing * 3)
    });
    waitForRendering(header);
    compare(harness.containedProblems(header), []);
    for (const t of harness.texts(header)) {
      if (t.text === header.title)
        compare(t.lineCount, 1);
    }
  }

  // The labels drop to icons before the title starts to elide: the row lays
  // title, spacer and Save/Discard with two gaps, and `compact` counts both
  function test_card_header_drops_labels_before_the_title_elides() {
    harness.configure({});
    const header = createTemporaryObject(cardHeaderComp, root, {
      "title": "Widgets",
      "dirty": true,
      "height": Widget.height * 2
    });
    const title = find(header, it => it.text === "Widgets" && it.truncated !== undefined, [])[0];
    const actions = find(header, it => it.fullWidth !== undefined && it.canReset !== undefined, [])[0];
    verify(title && actions);
    const edge = Math.ceil(title.implicitWidth) + 2 * Widget.spacing + actions.fullWidth;
    header.width = edge - 1;
    waitForRendering(header);
    compare(actions.compact, true, "a gap short");
    compare(title.truncated, false, "title whole, a gap short");
    header.width = edge;
    waitForRendering(header);
    compare(actions.compact, false, "at the edge");
    // the buttons lay a pixel wider than their label measure here (`fullWidth`)
    header.width = edge + Math.ceil(actions.width - actions.fullWidth);
    waitForRendering(header);
    compare(title.truncated, false, "title whole where the buttons fit");
  }

  // The count and the ? sit centred on the title's capitals (the band a
  // figure fills), not on the row's middle
  function test_card_header_count_and_help_sit_on_the_titles_capitals() {
    harness.configure({});
    failOnWarning(/Binding loop/);
    const header = createTemporaryObject(cardHeaderComp, root, {
      "title": "Dynamic Island",
      "count": 5,
      "help": "h",
      "width": 600,
      "height": Widget.height * 2
    });
    waitForRendering(header);
    const title = find(header, it => it.text === "Dynamic Island" && it.figureMiddle !== undefined, [])[0];
    const count = find(header, it => it.text === "5" && it.figureMiddle !== undefined, [])[0];
    const help = find(header, it => it.text === "help" && it.tip !== undefined, [])[0];
    verify(title && count && help);
    const zero = createTemporaryObject(zeroMetricsComp, root);
    const middle = title.mapToItem(header, 0, 0).y + title.baselineOffset - zero.tightBoundingRect.height / 2;
    verify(Math.abs(help.mapToItem(header, 0, 0).y + help.height / 2 - middle) <= 0.5, "the ? on the capitals' middle");
    verify(Math.abs(count.mapToItem(header, 0, 0).y + count.figureMiddle - middle) <= 0.5, "the count on the capitals' middle");
  }

  // `extrasRoom`: the width less the title, the gaps and Save/Discard (while
  // they show; an empty slot keeps its gap with no tools at the right)
  function test_card_header_extras_room() {
    harness.configure({});
    const header = createTemporaryObject(cardHeaderComp, root, {
      "title": "Widgets",
      "dirty": true,
      "width": 900,
      "height": Widget.height * 2
    });
    header.extras = [createTemporaryQmlObject("import QtQuick; Item { implicitWidth: 50 }", header)];
    const title = find(header, it => it.text === "Widgets" && it.truncated !== undefined, [])[0];
    const actions = find(header, it => it.fullWidth !== undefined && it.canReset !== undefined, [])[0];
    waitForRendering(header);
    const base = 900 - Math.ceil(title.implicitWidth) - 3 * Widget.spacing;
    compare(header.extrasRoom, base - actions.fullWidth, "dirty");
    header.dirty = false;
    compare(header.extrasRoom, base, "clean");
  }

  // Save shown only because a box holds typed text lays out like a dirty one
  function test_card_header_counts_typed_text() {
    harness.configure({});
    const header = createTemporaryObject(cardHeaderComp, root, {
      "title": "Widgets",
      "dirty": false,
      "height": Widget.height * 2
    });
    header.trailingTools = [createTemporaryQmlObject("import QtQuick; Item { implicitWidth: 30 }", header)];
    const title = find(header, it => it.text === "Widgets" && it.truncated !== undefined, [])[0];
    const actions = find(header, it => it.fullWidth !== undefined && it.canReset !== undefined, [])[0];
    try {
      EditsManager.typingField = header;
      EditsManager.typingWindow = header.Window.window;
      compare(actions.shown, true, "shown for typed text");
      const edge = Math.ceil(title.implicitWidth) + 30 + 3 * Widget.spacing + actions.fullWidth;
      header.width = edge - 1;
      waitForRendering(header);
      compare(actions.compact, true, "a gap short");
      compare(title.truncated, false, "title whole, a gap short");
      header.width = edge;
      waitForRendering(header);
      compare(actions.compact, false, "at the edge");
      // the buttons lay a pixel wider than their label measure here (`fullWidth`)
      header.width = edge + Math.ceil(actions.width - actions.fullWidth);
      waitForRendering(header);
      compare(title.truncated, false, "title whole where the buttons fit");
      header.extras = [createTemporaryQmlObject("import QtQuick; Item { implicitWidth: 50 }", header)];
      header.width = 900;
      waitForRendering(header);
      compare(header.extrasRoom, 900 - Math.ceil(title.implicitWidth) - 30 - 4 * Widget.spacing - actions.fullWidth, "extrasRoom");
    } finally {
      EditsManager.typingField = null;
      EditsManager.typingWindow = null;
    }
  }

  // An empty state: its text and hint wrap inside `maxWidth`
  function test_empty_state_holds_its_text_data() {
    return rows();
  }

  function test_empty_state_holds_its_text(data) {
    harness.configure(data);
    const state = createTemporaryObject(emptyStateComp, root, {
      "text": strings[data.key],
      "hint": strings[data.key],
      "maxWidth": data.width === "narrow" ? Widget.textPx(140) : Widget.textPx(400)
    });
    waitForRendering(state);
    compare(harness.containedProblems(state), []);
  }

  // An empty state given less room than its full height shows only the icon;
  // given its full height it keeps the text, hint and button
  function test_empty_state_keeps_to_its_room_data() {
    return rows();
  }

  function test_empty_state_keeps_to_its_room(data) {
    harness.configure(data);
    const state = createTemporaryObject(emptyStateComp, root, {
      "text": strings[data.key],
      "hint": strings[data.key],
      "actionText": "Retry",
      "maxWidth": Widget.textPx(400)
    });
    waitForRendering(state);
    const full = state.implicitHeight;
    state.availableHeight = full - 1;
    waitForRendering(state, 1000);
    verify(state.implicitHeight <= state.availableHeight + 0.5, `${state.implicitHeight} in ${state.availableHeight}`);
    state.availableHeight = full;
    waitForRendering(state, 1000);
    compare(state.implicitHeight, full);
  }

  // The coming-soon note holds its one line whole, centred in a body
  function test_coming_soon_holds_its_text_data() {
    return rows();
  }

  function test_coming_soon_holds_its_text(data) {
    harness.configure(data);
    const body = createTemporaryObject(bodyComp, root, {
      "width": Widget.textPx(data.width === "narrow" ? 160 : 400),
      "height": Widget.textPx(300)
    });
    const note = createTemporaryObject(comingSoonComp, body);
    waitForRendering(body);
    const line = find(note, it => it.text === "Coming soon" && it.truncated !== undefined, [])[0];
    verify(line, "the Coming soon line");
    compare(line.truncated, false);
    compare(line.lineCount, 1);
    compare(harness.containedProblems(body, true), []);
    fuzzyCompare(note.x + note.width / 2, body.width / 2, 0.5);
    fuzzyCompare(note.y + note.height / 2, body.height / 2, 0.5);
  }

  // A tool pane's empty state sits a third of the way down its body, centred
  function test_tool_pane_empty_state_sits_a_third_down() {
    const pane = createTemporaryObject(toolPaneEmptyComp, root, {
      "width": 400,
      "height": 600
    });
    waitForRendering(pane);
    const state = find(pane, it => it.text === "Nothing yet" && it.lineCount !== undefined, [])[0].parent;
    fuzzyCompare(state.parent.height, pane.bodyHeight, 1);
    fuzzyCompare(state.y, Math.max(Style.space4, Math.round(pane.bodyHeight / 3) - Style.iconXl), 1);
    fuzzyCompare(state.x + state.width / 2, state.parent.width / 2, 1);
  }

  // The key map: every blank (modifier) key's name whole in its key, and the
  // block scrolling sideways, never squeezing a keycap, when a big font makes
  // its keys wider than the panel
  function test_keyboard_map_keeps_modifier_names_whole_data() {
    return [
      {
        "tag": "520 px, font 14",
        "fontSize": 14,
        "width": 520,
        "scrolls": false
      },
      {
        "tag": "400 px, font 24",
        "fontSize": 24,
        "width": 400,
        "scrolls": true
      }
    ];
  }

  function find(item, test, out) {
    if (test(item))
      out.push(item);
    for (const child of item.children)
      find(child, test, out);
    if (item.contentItem && item.contentItem !== item)
      find(item.contentItem, test, out);
    return out;
  }

  function test_keyboard_map_keeps_modifier_names_whole(data) {
    harness.configure({
      "fontSize": data.fontSize
    });
    const map = createTemporaryObject(keyMapComp, root, {
      "width": data.width
    });
    waitForRendering(map);
    const keys = find(map, it => it.blank === true && it.entry !== undefined && it.entry.label !== "", []);
    verify(keys.length > 0);
    for (const key of keys) {
      const label = find(key, it => it.text === key.entry.label && it.lineCount !== undefined, [])[0];
      verify(label, key.entry.label);
      compare(label.truncated, false, key.entry.label);
      verify(label.implicitWidth <= key.width - Widget.px(4) + 0.5, `${key.entry.label}: ${label.implicitWidth} in ${key.width}`);
    }
    const scroller = find(map, it => it.flickableDirection !== undefined, [])[0];
    verify(scroller);
    compare(scroller.contentWidth > scroller.width, data.scrolls);
    verify(scroller.contentHeight > 0);
    compare(scroller.height, scroller.contentHeight);
  }

  function test_roles_hold_their_text_data() {
    const out = [];
    for (const row of rows())
      for (const role of ["micro", "caption", "body", "label", "title", "headline", "display"])
        out.push(Object.assign({}, row, {
          "role": role,
          "tag": `${role} ${row.tag}`
        }));
    return out.filter((_, i) => i % 7 === 0);
  }

  function test_roles_hold_their_text(data) {
    harness.configure(data);
    const box = createTemporaryObject(boxComp, root, {
      "width": data.width === "narrow" ? Widget.textPx(140) : Widget.textPx(400)
    });
    // a text with a bound (a fillWidth in a layout) in its box; a `none` text (a figure) is sized by its box
    const text = textComp.createObject(box, {
      "role": data.role,
      "text": strings[data.key],
      "maxLines": 3,
      "width": box.width
    });
    waitForRendering(box);
    const overflow = text.overflow || text._role.overflow;
    if (overflow !== "none")
      compare(harness.containedProblems(box), []);
    if (overflow === "line")
      compare(text.lineCount, 1);
    else if (overflow === "wrap")
      verify(text.lineCount <= 3);
  }

  Component {
    id: boxComp

    Item {
      height: 400
    }
  }

  // Native outside a zoom host, distance field inside one
  function test_render_type() {
    harness.configure({});
    const plain = createTemporaryObject(textComp, root, {
      "text": "plain"
    });
    compare(plain.renderType, Text.NativeRendering);
    const zoomed = createTemporaryObject(zoomComp, root);
    compare(zoomed.text.renderType, Text.QtRendering);
    zoomed.contentZoom = 1;
    compare(zoomed.text.renderType, Text.NativeRendering);
  }

  // The toolbar: one line wide, wrapping its trailing controls under the
  // search narrow, the search never under 160 px of text
  function test_tool_bar_wraps_and_keeps_its_search_data() {
    return rows().filter(r => r.key === "en");
  }

  function test_tool_bar_wraps_and_keeps_its_search(data) {
    harness.configure(data);
    const wide = data.width === "wide";
    const bar = createTemporaryObject(toolBarComp, root, {
      "width": wide ? Widget.textPx(900) : Widget.textPx(360)
    });
    waitForRendering(bar);
    compare(bar.wrapped, !wide);
    compare(harness.containedProblems(bar, true), []);
    const search = find(bar, it => it.clearable !== undefined, [])[0];
    verify(search);
    verify(search.width >= Widget.textPx(160) - 0.5, `${search.width}`);
    const identify = find(bar, it => it.text === "Identify" && it.lineCount !== undefined, [])[0];
    verify(identify);
    const y = identify.mapToItem(bar, 0, 0).y;
    if (wide)
      verify(y < search.height, `one line: ${y}`);
    else
      verify(y >= search.height, `second line: ${y}`);
  }

  // A section's header holds its title and count; a click while collapsible
  // emits `toggled` and leaves a bound `open` bound
  function test_list_section_holds_its_header_data() {
    return rows().filter(r => r.key === "en" || r.key === "token");
  }

  function test_list_section_holds_its_header(data) {
    harness.configure(data);
    const section = createTemporaryObject(listSectionComp, root, {
      "width": data.width === "narrow" ? Widget.textPx(200) : Widget.textPx(500),
      "title": strings[data.key]
    });
    section.open = Qt.binding(() => root.sectionOpen);
    waitForRendering(section);
    compare(harness.containedProblems(section, true), []);
    const toggles = createTemporaryObject(spyComp, root, {
      "target": section,
      "signalName": "toggled"
    });
    mouseClick(section, Widget.px(10), Widget.height / 2);
    compare(toggles.count, 1);
    compare(section.open, true);
    root.sectionOpen = false;
    compare(section.open, false);
    root.sectionOpen = true;
  }

  Component {
    id: spyComp

    SignalSpy {}
  }

  // An inspector header with every standard action: its texts inside, each
  // button shown and inside it
  function test_inspector_header_holds_its_actions_data() {
    return rows().filter(r => r.key === "en");
  }

  function test_inspector_header_holds_its_actions(data) {
    harness.configure(data);
    const header = createTemporaryObject(inspectorHeaderComp, root, {
      // never under the icon well and the four buttons
      "width": data.width === "narrow" ? Math.max(Widget.textPx(300), Widget.iconButton * 4 + (Widget.height + Widget.px(4)) + Widget.spacing * 6 + Widget.textPx(60)) : Widget.textPx(600)
    });
    waitForRendering(header);
    compare(harness.containedProblems(header, true), []);
    const buttons = find(header, it => it.iconText !== undefined && it.iconText !== "" && it.tooltipText !== undefined, []);
    compare(buttons.length, 4);
    for (const button of buttons) {
      verify(button.visible, button.iconText);
      const at = button.mapToItem(header, 0, 0);
      verify(at.x >= -0.5 && at.x + button.width <= header.width + 0.5, `${button.iconText} at ${at.x} in ${header.width}`);
    }
  }

  // A scrolling tab strip: four tabs at a big font in a narrow pane keep
  // every label whole, and the underline follows the current tab
  function test_scrollable_tabs_keep_their_labels_whole() {
    harness.configure({
      "fontSize": 24
    });
    const bar = createTemporaryObject(scrollTabsComp, root, {
      "width": Widget.textPx(240)
    });
    waitForRendering(bar);
    const flick = find(bar, it => it.flickableDirection !== undefined, [])[0];
    verify(flick);
    verify(flick.contentWidth > flick.width, "the strip overflows");
    for (const label of bar.tabs) {
      const text = find(bar, it => it.text === label && it.truncated !== undefined, [])[0];
      verify(text, label);
      compare(text.truncated, false, label);
    }
    bar.currentIndex = 3;
    tryVerify(() => flick.contentX > 0);
    const tab = bar._current;
    const inStrip = tab.mapToItem(flick.contentItem, 0, 0).x - flick.contentX;
    verify(inStrip >= -0.5 && inStrip + tab.width <= flick.width + 0.5, "the current tab is in view");
    const mark = find(bar, it => it.radius !== undefined && it.height === Widget.px(2) && it.visible, [])[0];
    verify(mark);
    tryVerify(() => Math.abs(mark.x + mark.width / 2 - (tab.mapToItem(flick.contentItem, 0, 0).x + tab.width / 2)) < 1);
    bar.width = Widget.textPx(2000);
    waitForRendering(bar);
    fuzzyCompare(bar._current.width, bar._current.implicitWidth, 1, "a tab keeps its own width");
    const tabs = Array.from(new Set(find(bar, it => it.checked !== undefined && bar.tabs.includes(it.text), []))).sort((a, b) => a.x - b.x);
    compare(tabs.length, bar.tabs.length);
    fuzzyCompare(tabs[0].x, 0, 0.5, "first tab at the start");
    for (let i = 1; i < tabs.length; i++)
      fuzzyCompare(tabs[i].x, tabs[i - 1].x + tabs[i - 1].width + bar.spacing, 0.5, "packed, not spread");
    compare(flick.interactive, false, "a strip that fits doesn't flick");
  }

  // A marked tab shows one unsaved dot, after its label and inside the tab
  function test_marked_tab_shows_one_dot_after_its_label() {
    harness.configure({});
    const bar = createTemporaryObject(markedTabsComp, root, {
      "width": Widget.textPx(400)
    });
    waitForRendering(bar);
    // (find walks a tab's content item twice)
    const dots = find(bar, it => it.shown !== undefined && it.tone !== undefined, []).filter((d, i, all) => all.indexOf(d) === i);
    compare(dots.length, 4);
    tryVerify(() => dots.filter(dot => dot.visible).length === 1);
    const dot = dots.find(d => d.visible);
    const tab = find(bar, it => it.text === "Surface" && it.checked !== undefined, [])[0];
    verify(tab, "the Surface tab");
    const label = find(tab, it => it.text === "Surface" && it.truncated !== undefined, [])[0];
    const dotAt = dot.mapToItem(bar, 0, 0).x;
    const labelAt = label.mapToItem(bar, 0, 0).x;
    const tabAt = tab.mapToItem(bar, 0, 0).x;
    verify(dotAt >= labelAt + label.width - 0.5, "after the label");
    verify(dotAt + dot.width <= tabAt + tab.width + 0.5, "inside its tab");
    compare(dots.indexOf(dot), 1, "on the second tab");
  }

  // A tab bar that does not scroll keeps the tab's own padding
  function test_plain_tabs_keep_their_padding() {
    harness.configure({});
    const bar = createTemporaryObject(plainTabsComp, root, {
      "width": Widget.textPx(300)
    });
    waitForRendering(bar);
    verify(bar._current);
    const bare = Qt.createQmlObject("import QtQuick.Controls; TabButton {}", root);
    compare(bar._current.leftPadding, bare.leftPadding, "the tab's own left padding");
    compare(bar._current.rightPadding, bare.rightPadding, "and right");
    bare.destroy();
  }

  // A plain bar at its own width holds its widest tab whole, the tabs equal
  function test_plain_tabs_keep_their_labels_whole() {
    for (const size of [undefined, 24]) {
      harness.configure(size === undefined ? {} : {
        "fontSize": size
      });
      const bar = createTemporaryObject(equalTabsComp, root);
      waitForRendering(bar);
      compare(bar.width, bar.implicitWidth, "the bar at its own width");
      const tabs = [...new Set(find(bar, it => it.marked !== undefined && it.activeColor !== undefined, []))];
      compare(tabs.length, 2);
      for (const label of bar.tabs) {
        const text = find(bar, it => it.text === label && it.truncated !== undefined, [])[0];
        verify(text, label);
        compare(text.truncated, false, label);
      }
      for (const tab of tabs)
        verify(tab.width >= tab.implicitWidth - 0.5, tab.text + " is as wide as it needs");
      fuzzyCompare(tabs[0].width, tabs[1].width, 0.5, "the tabs are equal");
    }
  }

  // A row with three badges and two actions at the narrowest width: every
  // badge visible and inside the row, the actions' room reserved while they
  // are hidden
  function test_list_entry_row_keeps_its_badges_data() {
    return rows().filter(r => r.key === "en");
  }

  function test_list_entry_row_keeps_its_badges(data) {
    harness.configure(data);
    const row = createTemporaryObject(richRowComp, root, {
      "width": 4000
    });
    waitForRendering(row);
    verify(!row.revealed);
    // The narrowest: what the badges, the dot and the actions need, and 60 px of text for the name
    const parts = find(row, it => (it.tone !== undefined && it.border !== undefined) || (it.iconText !== undefined && it.row !== undefined && it.visible), []);
    let needed = Widget.padding * 1.5 + Style.iconSm * 1.5 + Widget.px(20) + Widget.textPx(60);
    for (const part of parts)
      needed += part.width + Widget.spacing;
    row.width = data.width === "narrow" ? Math.max(Widget.textPx(300), needed) : Math.max(Widget.textPx(500), needed);
    waitForRendering(row);
    const chips = find(row, it => it.tone !== undefined && it.text !== undefined && it.lineCount === undefined && it.border !== undefined, []);
    verify(chips.length >= 3, `${chips.length} chips`);
    const actions = find(row, it => it.iconText !== undefined && it.row !== undefined && it.visible, []);
    compare(actions.length, 2);
    for (const action of actions) {
      verify(action.width > 0);
      compare(action.opacity, 0.35);
      const at = action.mapToItem(row, 0, 0);
      verify(at.x >= 0 && at.x + action.width <= row.width + 0.5, "action inside");
    }
    const firstAction = actions[0].mapToItem(row, 0, 0).x;
    for (const chip of chips) {
      const at = chip.mapToItem(row, 0, 0);
      verify(chip.visible && at.x >= 0 && at.x + chip.width <= row.width + 0.5, `${chip.text} inside: ${at.x} + ${chip.width} of ${row.width}`);
      verify(at.x + chip.width <= firstAction + 0.5, `${chip.text} clear of the actions`);
    }
  }

  // The lists' keyboard route
  function test_list_rows_keyboard_route() {
    harness.configure({});
    const rows = createTemporaryObject(keyRowsComp, root);
    waitForRendering(rows);
    // Up and Down walk the rows, skipping their actions
    rows.rowA.forceActiveFocus();
    verify(rows.rowA.activeFocus);
    keyClick(Qt.Key_Down);
    verify(rows.rowB.activeFocus, "Down reaches the next row");
    keyClick(Qt.Key_Down);
    verify(rows.rowB.activeFocus, "and stops at the end of the list");
    keyClick(Qt.Key_Up);
    verify(rows.rowA.activeFocus, "Up goes back");
    // Delete runs the page's remove; a page that blocks it changes nothing
    keyClick(Qt.Key_Delete);
    compare(rows.removed, 0);
    rows.blocked = false;
    keyClick(Qt.Key_Delete);
    compare(rows.removed, 1);
    // Escape: an unselected row leaves it to the host, a selected one takes it
    keyClick(Qt.Key_Escape);
    compare(rows.escapes, 0);
    compare(rows.escapesSeen, 1);
    rows.rowA.selected = true;
    keyClick(Qt.Key_Escape);
    compare(rows.escapes, 1);
    compare(rows.escapesSeen, 1);
    // A selected row of a list that clears nothing leaves Escape to the host
    rows.rowA.selected = false;
    rows.rowB.selected = true;
    rows.rowB.forceActiveFocus();
    keyClick(Qt.Key_Escape);
    compare(rows.escapes, 1);
    compare(rows.escapesSeen, 2);
    rows.rowB.selected = false;
    rows.rowA.selected = true;
    rows.rowA.forceActiveFocus();
    // Tab: the row's actions, then out of the list, never the next row
    keyClick(Qt.Key_Tab);
    verify(rows.actionA1.activeFocus, "Tab reaches the first action");
    keyClick(Qt.Key_Tab);
    verify(rows.actionA2.activeFocus, "then the second");
    keyClick(Qt.Key_Tab);
    verify(rows.after.activeFocus, "then the item after the list");
    verify(!rows.rowB.activeFocus);
    rows.actionA1.forceActiveFocus();
    keyClick(Qt.Key_Backtab);
    verify(rows.rowA.activeFocus, "Shift+Tab from the first action is the row");
  }

  // Tab reaches the row's leading controls, then its actions, then out
  function test_list_row_tab_reaches_leading_controls() {
    harness.configure({});
    const c = createTemporaryObject(leadingRowComp, root);
    waitForRendering(c);
    c.row.forceActiveFocus();
    keyClick(Qt.Key_Tab);
    verify(c.sw.activeFocus, "Tab reaches the switch");
    keyClick(Qt.Key_Tab);
    verify(c.action.activeFocus, "then the action");
    keyClick(Qt.Key_Tab);
    verify(c.after.activeFocus, "then the item after the list");
    c.sw.forceActiveFocus();
    keyClick(Qt.Key_Backtab);
    verify(c.row.activeFocus, "Shift+Tab from the switch is the row");
  }

  // Up and Down step over a section's header controls
  function test_list_rows_walk_across_section_headers() {
    harness.configure({});
    const c = createTemporaryObject(twoSectionsComp, root);
    waitForRendering(c);
    c.a2.forceActiveFocus();
    keyClick(Qt.Key_Down);
    verify(c.b1.activeFocus, "Down crosses the next header");
    keyClick(Qt.Key_Up);
    verify(c.a2.activeFocus, "Up crosses it back");
    c.b2.forceActiveFocus();
    keyClick(Qt.Key_Down);
    verify(c.b2.activeFocus, "the end of the list stays");
  }

  // A pane with an empty state hides its body and shows the state, top-anchored at the same place in the three kinds (so its icon stays still)
  function test_tool_pane_shows_its_empty_state() {
    harness.configure({});
    const pane = createTemporaryObject(toolPaneComp, root, {
      "width": 420,
      "height": 500,
      "emptyKind": "none",
      "emptyIcon": "widgets",
      "emptyText": "No rules yet",
      "emptyHint": "Add one",
      "emptyActionText": "Add a rule"
    });
    waitForRendering(pane);
    const child = find(pane, it => it.objectName === "paneChild", [])[0];
    verify(child);
    verify(!child.visible, "the body is hidden");
    const states = () => Array.from(new Set(find(pane, it => it.hint !== undefined && it.actionText !== undefined && it.availableHeight !== undefined, [])));
    compare(states().length, 1);
    const none = states()[0].mapToItem(pane, 0, 0).y;
    pane.emptyKind = "select";
    pane.emptyText = "Select a rule";
    pane.emptyHint = "";
    pane.emptyActionText = "";
    waitForRendering(pane);
    compare(states().length, 1);
    compare(states()[0].mapToItem(pane, 0, 0).y, none);
    pane.emptyKind = "results";
    pane.emptyText = "Nothing matches";
    pane.emptyActionText = "Clear search";
    waitForRendering(pane);
    compare(states()[0].mapToItem(pane, 0, 0).y, none);
    pane.emptyKind = "";
    waitForRendering(pane);
    verify(child.visible, "the body is back");
    compare(states().length, 0);
  }

  // A hidden toolbar leaves no gap under the tabs
  function test_tool_pane_hidden_toolbar_takes_no_gap() {
    harness.configure({});
    const sizes = {
      "width": 420,
      "height": 500
    };
    const withBar = createTemporaryObject(toolPaneToolbarComp, root, sizes);
    const without = createTemporaryObject(toolPaneToolbarComp, root, sizes);
    waitForRendering(withBar);
    waitForRendering(without);
    const bar = find(without, it => it.objectName === "paneToolbar", [])[0];
    verify(bar);
    bar.destroy();
    wait(0);
    waitForRendering(without);
    const bodyY = pane => find(pane, it => it.objectName === "paneChild", [])[0].mapToItem(pane, 0, 0).y;
    compare(bodyY(withBar), bodyY(without));
  }

  // A pinned list cut at its cap shows its edge (a separator and a scroll bar); a short one shows neither
  function test_tool_pane_pinned_overflow_shows_its_edge() {
    harness.configure({});
    const pane = createTemporaryObject(toolPanePinnedComp, root, {
      "width": 400,
      "height": 600
    });
    waitForRendering(pane);
    const edge = find(pane, it => it.objectName === "pinnedEdge", [])[0];
    verify(edge);
    verify(edge.visible, "the cut list shows its edge");
    const area = find(pane, it => it.cut !== undefined && it.maxHeight !== undefined, [])[0];
    verify(area, "the pinned area");
    verify(area.height <= Math.round(600 * 0.4));
    const child = find(pane, it => it.objectName === "paneChild", [])[0];
    verify(child.mapToItem(pane, 0, 0).y >= edge.mapToItem(pane, 0, 0).y + edge.height, "the body starts below the edge");
    pane.rows = 2;
    waitForRendering(pane);
    verify(!edge.visible, "a short list has no edge");
  }

  // The work area's well fills its box: no band under it, its top meets the status line
  function test_work_area_well_fills_its_box() {
    harness.configure({});
    const area = createTemporaryObject(workAreaComp, root, {
      "width": 900,
      "height": 700
    });
    waitForRendering(area);
    const work = find(area, it => it.objectName === "work", [])[0];
    verify(work);
    verify(work.height > 0);
    verify(Math.abs(work.mapToItem(area, 0, work.height).y - area.height) <= Widget.padding + 1, "the well reaches the box's bottom");
    verify(work.mapToItem(area, 0, 0).y < area.height / 3, "and starts near the top ");
  }

  // A status line hidden at load shows once its child does
  function test_work_area_status_line_shows_later() {
    harness.configure({});
    const area = createTemporaryObject(workAreaComp, root, {
      "width": 400,
      "height": 300
    });
    waitForRendering(area);
    const child = find(area, it => it.objectName === "statusChild", [])[0];
    verify(child);
    const before = area.implicitHeight;
    child.visible = true;
    waitForRendering(area);
    verify(child.visible, "the status line shows");
    verify(area.implicitHeight > before, "and takes room");
  }

  // A status line adds its height and one gap: with none showing, the gap the column puts after the status box is taken back
  function test_work_area_status_line_adds_one_gap() {
    harness.configure({});
    const area = createTemporaryObject(workAreaComp, root, {
      "width": 400,
      "height": 300
    });
    waitForRendering(area);
    const work = find(area, it => it.objectName === "work", [])[0];
    const child = find(area, it => it.objectName === "statusChild", [])[0];
    verify(work && child);
    const top = () => work.mapToItem(area, 0, 0).y;
    const before = top();
    child.visible = true;
    waitForRendering(area);
    fuzzyCompare(top() - before, child.height + Widget.spacing, 0.5, "showing the status adds its line and one gap: with none, the gap was taken back");
  }

  // `statusLines`: the status rows take that many caption lines, shown or not:
  // the well doesn't move as a row shows
  function test_work_area_status_lines_hold_the_well_still() {
    harness.configure({});
    const area = createTemporaryObject(workAreaComp, root, {
      "width": 300,
      "height": 400,
      "statusLines": 1
    });
    waitForRendering(area);
    const work = find(area, it => it.objectName === "work", [])[0];
    const child = find(area, it => it.objectName === "statusChild", [])[0];
    verify(work && child);
    const box = child.parent.parent.parent;
    const metrics = createTemporaryObject(captionMetricsComp, root);
    const place = () => [work.mapToItem(area, 0, 0).y, work.height];
    const hidden = place();
    child.visible = true;
    waitForRendering(area);
    compare(place(), hidden, "the well stays put as the row shows");
    verify(child.mapToItem(box, 0, 0).y + child.height <= box.height + 0.5, "the row sits whole in the room");
    compare(box.height, Math.ceil(metrics.lineSpacing), "one line of room");
  }

  // `statusRoom` set above the lines' default (one row of buttons): the room
  // is that tall, the well holds still, a shown row fits
  function test_work_area_status_room_holds_a_button_row_still() {
    harness.configure({});
    const area = createTemporaryObject(workAreaRoomComp, root, {
      "width": 300,
      "height": 400
    });
    waitForRendering(area);
    const work = find(area, it => it.objectName === "work", [])[0];
    const row = find(area, it => it.objectName === "buttonRow", [])[0];
    verify(work && row);
    const box = row.parent.parent.parent;
    area.statusRoom = Widget.height;
    const place = () => [work.mapToItem(area, 0, 0).y, work.height];
    waitForRendering(area);
    const first = place();
    row.visible = true;
    waitForRendering(area);
    compare(place(), first, "the well stays put as the row shows");
    compare(box.height, area.statusRoom, "the room is the set statusRoom");
    verify(row.mapToItem(box, 0, 0).y + row.height <= box.height, "the row sits whole in the room");
    row.visible = false;
    waitForRendering(area);
    compare(place(), first, "and as it goes");
  }

  // Groups flow into columns: a hidden one takes no column, none overlaps
  // another, and showing it later lays it out again
  function test_group_columns_flow_their_units() {
    harness.configure({});
    const columns = createTemporaryObject(groupColumnsComp, root, {
      "width": 1240
    });
    const unit = name => find(columns, it => it.objectName === name, [])[0];
    tryVerify(() => columns.height > 0);
    compare(columns.count, 2);
    compare(unit("a").x, 0);
    compare(unit("a").y, 0);
    compare(unit("b").y, unit("a").height + Style.space2);
    compare(unit("d").x, unit("a").width + Style.cardGap);
    compare(unit("d").y, 0);
    verify(unit("a").width >= Style.columnMin && unit("a").width <= Math.round(1.25 * Style.columnTarget), `${unit("a").width}`);
    compare(unit("hidden").width, 0);
    unit("hidden").visible = true;
    tryVerify(() => unit("hidden").width > 0);
    const placed = ["a", "b", "hidden", "d"].map(unit);
    for (const one of placed)
      for (const other of placed)
        if (one !== other && one.x === other.x)
          verify(one.y + one.height <= other.y || other.y + other.height <= one.y, `${one.objectName} overlaps ${other.objectName}`);
  }

  // A filter chip holds its word, shows a check only while on and is
  // tall enough for it
  function test_toggle_chip_holds_its_text_data() {
    return rows().filter(r => r.width === "narrow");
  }

  function test_toggle_chip_holds_its_text(data) {
    harness.configure(data);
    const chip = createTemporaryObject(toggleChipComp, root, {
      "text": strings[data.key]
    });
    waitForRendering(chip);
    compare(harness.containedProblems(chip, true), []);
    const checks = () => find(chip, it => it.text === "check" && it.visible, []);
    compare(checks().length, 0);
    chip.checked = true;
    waitForRendering(chip);
    compare(checks().length, 1);
    compare(harness.containedProblems(chip, true), []);
    verify(chip.height >= Widget.smallHeight);
    const toggles = createTemporaryObject(spyComp, root, {
      "target": chip,
      "signalName": "toggled"
    });
    mouseClick(chip);
    compare(toggles.count, 1);
  }

  // A row with a leading slot and a subtitle: the subtitle on the label's
  // line, after it, within a quarter of the row
  function test_list_entry_row_subtitle_and_leading() {
    harness.configure({});
    const row = createTemporaryObject(bindShapedComp, root, {
      "width": Widget.textPx(900)
    });
    waitForRendering(row);
    const label = find(row, it => it.text === row.label && it.lineCount !== undefined, [])[0];
    const subtitle = find(row, it => it.text === row.subtitle && it.lineCount !== undefined, [])[0];
    verify(label && subtitle);
    verify(subtitle.visible);
    const labelAt = label.mapToItem(row, 0, 0);
    const subtitleAt = subtitle.mapToItem(row, 0, 0);
    verify(subtitleAt.x >= labelAt.x + label.paintedWidth - 0.5, "after the label");
    verify(Math.abs(subtitleAt.y + subtitle.height / 2 - (labelAt.y + label.height / 2)) < Math.max(label.height, subtitle.height), "on the label's line");
    verify(subtitle.width <= row.width * 0.25 + 0.5, `${subtitle.width} of ${row.width}`);
    const keycaps = find(row, it => it.objectName === "keycaps", [])[0];
    verify(keycaps.mapToItem(row, 0, 0).x < labelAt.x, "leading before the label");
    row.subtitle = "";
    waitForRendering(row);
    verify(!subtitle.visible);
  }

  // A bind-shaped row, selected and hovered at the narrowest width: every
  // badge visible, inside the row and clear of the ×
  function test_bind_shaped_row_keeps_its_badges_data() {
    return rows().filter(r => r.key === "en");
  }

  function test_bind_shaped_row_keeps_its_badges(data) {
    harness.configure(data);
    const row = createTemporaryObject(bindShapedComp, root, {
      "width": 4000,
      "selected": true,
      // As BindListRow: the action's name shows only in a wide row
      "subtitle": ""
    });
    waitForRendering(row);
    const badges = find(row, it => it.tip !== undefined && it.text !== "" && it.level === undefined, []);
    compare(badges.length, 4);
    const action = find(row, it => it.iconText !== undefined && it.row !== undefined, [])[0];
    verify(action);
    const switchItem = find(row, it => it.compact === true && it.checkable !== undefined, [])[0];
    verify(switchItem);
    let needed = 0;
    for (let pass = 0; pass < 2; pass++) {
      row.width = Math.max(Widget.textPx(300), needed);
      needed = Widget.padding * 1.5 + Style.iconSm * 1.5 + Widget.px(20) + Widget.textPx(60) + switchItem.width + row.keyGroup + Widget.spacing * 4 + action.width + Widget.spacing;
      for (const badge of badges)
        needed += badge.width + Widget.spacing;
    }
    row.width = Math.max(Widget.textPx(300), needed);
    mouseMove(row, row.width / 2, row.height / 2);
    waitForRendering(row);
    verify(row.revealed);
    tryCompare(action, "opacity", 1);
    // waitForRendering can return on a frame from before the width change; read x once the layout has run
    verify(waitForPolish(row.Window.window), "laid out at its width");
    const actionAt = action.mapToItem(row, 0, 0).x;
    verify(actionAt + action.width <= row.width + 0.5, "× inside");
    for (const badge of badges) {
      const at = badge.mapToItem(row, 0, 0);
      verify(badge.visible && at.x >= 0 && at.x + badge.width <= row.width + 0.5, `${badge.text} inside: ${at.x} + ${badge.width} of ${row.width}`);
      verify(at.x + badge.width <= actionAt + 0.5, `${badge.text} clear of the ×`);
    }
  }

  // Rows with one to four keycaps put their labels at one x
  function test_bind_shaped_rows_align_their_labels() {
    harness.configure({});
    let x = -1;
    for (let keys = 1; keys <= 4; keys++) {
      const row = createTemporaryObject(bindShapedComp, root, {
        "width": Widget.textPx(700),
        "keys": keys
      });
      waitForRendering(row);
      const label = find(row, it => it.text === row.label && it.lineCount !== undefined, [])[0];
      const at = label.mapToItem(row, 0, 0).x;
      if (x < 0)
        x = at;
      compare(at, x, `${keys} keycaps`);
    }
  }

  // A struck-through, dimmed row: the strike on its name, the name faint
  function test_list_entry_row_strikes_and_dims() {
    harness.configure({});
    const row = createTemporaryObject(plainRowComp, root, {
      "width": Widget.textPx(400),
      "strikeout": true,
      "dimmed": true
    });
    waitForRendering(row);
    const label = find(row, it => it.text === row.label && it.lineCount !== undefined, [])[0];
    verify(label.font.strikeout);
    const near = (a, b) => Math.abs(a.r - b.r) + Math.abs(a.g - b.g) + Math.abs(a.b - b.b) + Math.abs(a.a - b.a) < 0.02;
    tryVerify(() => near(label.color, Style.textFaint));
    const plain = createTemporaryObject(plainRowComp, root, {
      "width": Widget.textPx(400)
    });
    waitForRendering(plain);
    verify(!find(plain, it => it.text === plain.label && it.lineCount !== undefined, [])[0].font.strikeout);
  }

  // An issue shows an IssueIcon with its tip; none builds nothing
  function test_list_entry_row_shows_its_issue() {
    harness.configure({});
    const row = createTemporaryObject(plainRowComp, root, {
      "width": Widget.textPx(400)
    });
    waitForRendering(row);
    const icon = () => find(row, it => it.level !== undefined && it.tip !== undefined, [])[0];
    verify(!icon());
    row.issue = "warning";
    row.issueTip = "Bound more than once";
    waitForRendering(row);
    verify(icon().visible);
    compare(icon().tip, "Bound more than once");
    compare(icon().level, "warning");
    row.issue = "error";
    compare(icon().level, "error");
  }

  Component {
    id: workAreaToolsComp

    WorkArea {
      title: "Widgets"
      dirty: true
      undoRedo: Item {
        objectName: "undoProbe"
        implicitWidth: 40
        implicitHeight: 20
      }
    }
  }

  // A section's count sits at the far right edge (the line runs between it
  // and the title); a long title elides and the count stays in
  function test_list_section_count_sits_at_the_right() {
    harness.configure({});
    const section = createTemporaryObject(listSectionComp, root, {
      "width": Widget.textPx(500),
      "title": "Your rules",
      "hint": ""
    });
    waitForRendering(section);
    let title = find(section, it => it.text === "Your rules", [])[0];
    let count = find(section, it => it.text === "3", [])[0];
    verify(title && count);
    const titleAt = title.mapToItem(section, 0, 0);
    const countAt = count.mapToItem(section, 0, 0);
    verify(countAt.x > titleAt.x + title.width + Widget.spacing, `count at ${countAt.x}, title ends ${titleAt.x + title.width}`);
    verify(Math.abs(countAt.x + count.width - section.width) <= 1, `count's right edge ${countAt.x + count.width}`);

    const narrow = createTemporaryObject(listSectionComp, root, {
      "width": Widget.textPx(200),
      "title": "A very long title for a section that has little room at all",
      "hint": ""
    });
    waitForRendering(narrow);
    title = find(narrow, it => it.text === narrow.title, [])[0];
    count = find(narrow, it => it.text === "3", [])[0];
    verify(title && count);
    verify(count.visible);
    verify(title.truncated, "the title elides");
    compare(harness.containedProblems(narrow, true), []);
  }

  // Undo / redo sit at the right, before Save, and the title is left of them
  function test_work_area_tools_sit_by_the_actions() {
    harness.configure({});
    const area = createTemporaryObject(workAreaToolsComp, root, {
      "width": 900,
      "height": 300
    });
    waitForRendering(area);
    const probe = find(area, it => it.objectName === "undoProbe", [])[0];
    const save = find(area, it => it.text === "Save" && it.iconText !== undefined, [])[0] ?? find(area, it => it.text === "Save", [])[0];
    const title = find(area, it => it.text === "Widgets", [])[0];
    verify(probe && save && title);
    const probeAt = probe.mapToItem(area, 0, 0);
    const saveAt = save.mapToItem(area, 0, 0);
    const titleAt = title.mapToItem(area, 0, 0);
    verify(probeAt.x > area.width / 2, `probe at ${probeAt.x}`);
    verify(probeAt.x + probe.width <= saveAt.x + 0.5, `probe ends ${probeAt.x + probe.width}, Save at ${saveAt.x}`);
    verify(titleAt.x + title.width < probeAt.x, "the title is left of it");
  }

  // A pane's `headerIcon` shows before its title; empty, nothing and the
  // title stays where it was
  function test_tool_pane_title_icon() {
    harness.configure({});
    const plain = createTemporaryObject(toolPaneComp, root, {
      "width": 420,
      "height": 500
    });
    waitForRendering(plain);
    const plainTitle = find(plain, it => it.text === "Window rules", [])[0];
    verify(plainTitle);
    verify(find(plain, it => it.text === "widgets" && it.visible, []).length === 0, "no icon without headerIcon");
    const plainX = plainTitle.mapToItem(plain, 0, 0).x;
    const pane = createTemporaryObject(toolPaneComp, root, {
      "width": 420,
      "height": 500,
      "headerIcon": "widgets"
    });
    waitForRendering(pane);
    const icon = find(pane, it => it.text === "widgets" && it.visible, [])[0];
    const title = find(pane, it => it.text === "Window rules", [])[0];
    verify(icon && title);
    const iconRight = icon.mapToItem(pane, 0, 0).x + icon.width;
    verify(iconRight <= title.mapToItem(pane, 0, 0).x + 0.5, `icon ends ${iconRight}, title at ${title.mapToItem(pane, 0, 0).x}`);
    verify(title.mapToItem(pane, 0, 0).x > plainX, "the title moved right of the icon");
  }

  // An OSD card holds its title (one line) and its faint line (at most its
  // cap) in its box, whatever the text, at its narrowest and its widest
  function test_osd_card_holds_its_text_data() {
    return rows();
  }

  function test_osd_card_holds_its_text(data) {
    harness.configure(data);
    const card = createTemporaryObject(osdCardComp, root, {
      "title": strings[data.key],
      "subtitle": strings[data.key] + " " + strings[data.key]
    });
    waitForRendering(card);
    card.width = card.implicitWidth;
    card.height = card.implicitHeight;
    compare(harness.containedProblems(card, true), []);
    verify(card.implicitWidth <= card.maxWidth + 1, "never wider than its widest");
    for (const t of harness.texts(card, true)) {
      if (t.text === card.title)
        compare(t.lineCount, 1);
    }
  }

  // An OSD tile's label stays inside the square and on one line
  function test_osd_tile_holds_its_label_data() {
    return rows();
  }

  function test_osd_tile_holds_its_label(data) {
    // the floor of a fitted size (Style.typeMicro) is the font's, so at font 32
    // a Japanese line (the harness has no CJK font: its fallback's line is 1.9
    // em) is taller than the square; layout codes are Latin
    if (data.fontSize === 32 && data.key === "ja")
      skip("no CJK font in the harness");
    harness.configure(data);
    const tile = createTemporaryObject(osdTileComp, root, {
      "t": {
        "label": strings[data.key],
        "on": data.width === "wide"
      }
    });
    waitForRendering(tile);
    compare(harness.containedProblems(tile, true), []);
    for (const t of harness.texts(tile, true))
      compare(t.lineCount, 1);
  }

  // A title never moves the tools; Save and Discard take room only while
  // they show (the divider before them too), so the tools move left then
  function test_work_area_tools_move_with_save() {
    harness.configure({});
    const probeEdge = (title, dirty) => {
      const area = createTemporaryObject(workAreaToolsComp, root, {
        "width": 900,
        "height": 300,
        "title": title,
        "dirty": dirty
      });
      waitForRendering(area);
      const probe = find(area, it => it.objectName === "undoProbe", [])[0];
      verify(probe);
      return {
        "edge": probe.mapToItem(area, 0, 0).x + probe.width,
        "area": area,
        "separator": find(area, it => it.backTone !== undefined && it.strong !== undefined && it.accent !== undefined, [])[0]
      };
    };
    const short = "Widgets";
    const long = "A much longer editor title than that";
    const cleanShort = probeEdge(short, false);
    const cleanLong = probeEdge(long, false);
    const dirtyShort = probeEdge(short, true);
    const dirtyLong = probeEdge(long, true);
    verify(Math.abs(cleanShort.edge - cleanLong.edge) < 0.5, "clean: a title moves the tools");
    verify(Math.abs(dirtyShort.edge - dirtyLong.edge) < 0.5, "dirty: a title moves the tools");
    verify(Math.abs(cleanShort.edge - (900 - Widget.padding)) <= 1, `clean edge ${cleanShort.edge}`);
    verify(cleanShort.separator, "the separator");
    verify(!cleanShort.separator.visible, "separator shown while clean");
    verify(dirtyShort.separator.visible, "separator hidden while dirty");
    const actions = find(dirtyShort.area, it => it.fullWidth !== undefined && it.canReset !== undefined, [])[0];
    verify(actions);
    verify(cleanShort.edge - dirtyShort.edge >= actions.fullWidth - 0.5, `moved ${cleanShort.edge - dirtyShort.edge}, Save + Discard ${actions.fullWidth}`);
  }
}
