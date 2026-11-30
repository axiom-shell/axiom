pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import qs.config
import qs.services.system
import qs.components.reusable
import qs.components.content.base
import qs.components.content.parts

// The clipboard history (ClipboardManager, as the launcher's ":" lists it):
// pinned clips first, then the newest, with a search field. Click a clip to
// copy it back; on hover, pin it (kept through restarts and Clear) or
// remove it. Images show a thumbnail. In a wide card the clips sit in
// columns, with two-line previews. A short card is the newest clip with a
// copy button.
// properties: { showHeader, showSearch, showImages, grow }
Panel {
  id: root

  readonly property string query: field.text.trim().toLowerCase()
  readonly property bool off: !ClipboardManager.enabled
  // The compositor offers no clipboard control
  readonly property bool missing: ClipboardManager.unsupported
  // What the list can show: image entries only with showImages
  readonly property var shown: root.properties.showImages ? ClipboardManager.shown : ClipboardManager.shown.filter(e => !ClipboardManager.isImage(e))
  readonly property var clips: root.query === "" ? root.shown : root.shown.filter(e => ClipboardManager.labelOf(e).toLowerCase().includes(root.query) || (e.text ?? "").toLowerCase().includes(root.query))
  readonly property var newest: ClipboardManager.pins.length > 0 || ClipboardManager.entries.length > 0 ? (ClipboardManager.entries[0] ?? ClipboardManager.pins[0]) : null
  // The clip copied last, for a moment, as feedback
  property string copiedId: ""
  // Clear asks twice
  property bool confirmClear: false

  // One row: the newest clip and a copy button
  readonly property bool strip: root.embedded && root.innerHeight < Appearance.fontSize * 7
  readonly property bool showHeader: root.properties.showHeader && (!root.embedded || root.innerHeight >= Appearance.fontSize * 10)
  readonly property bool showSearch: root.properties.showSearch && !root.strip && (!root.embedded || root.innerHeight >= Appearance.fontSize * 9)
  // Columns of clips in a wide card
  readonly property int columns: root.embedded ? Math.max(1, Math.floor((root.innerWidth + Widget.spacing) / (Appearance.fontSize * 22))) : 1
  // Two lines of a clip when a column is wide enough for them to read as a
  // preview
  readonly property int titleLines: (root.embedded ? root.innerWidth / root.columns : root.implicitWidth) >= Appearance.fontSize * 18 ? 2 : 1
  // Every row one height, so columns line up: the title's lines and the
  // detail under them
  readonly property real rowHeight: Math.ceil(Appearance.fontSize * (root.titleLines > 1 ? 3.6 : 2.4)) + Widget.spacing * 2

  implicitWidth: Widget.textPx(400)
  fullMinWidth: Appearance.fontSize * 11
  fullMinHeight: Appearance.fontSize * 3.5
  wantsKeyboardFocus: root.showSearch
  spacing: Widget.spacing
  wantedHeight: root.compact || root.strip ? 0 : root.height > 0 ? root.height + list.contentHeight - list.height : 0

  // The text with its lines run together (a preview), or what an image is
  function previewOf(entry) {
    if (ClipboardManager.isImage(entry))
      return ClipboardManager.labelOf(entry);
    return entry.text.trim().slice(0, 400).replace(/\s+/g, " ");
  }

  function copy(entry) {
    ClipboardManager.copy(entry);
    root.copiedId = entry.id;
    copiedReset.restart();
  }

  Timer {
    id: copiedReset
    interval: 1500
    onTriggered: root.copiedId = ""
  }
  Timer {
    running: root.confirmClear
    interval: 3000
    onTriggered: root.confirmClear = false
  }

  compactContent: CompactFigure {
    icon: "content_paste"
    iconColor: root.off ? Style.textMuted : Style.accent
    value: root.off ? "" : String(root.shown.length)
    label: root.off ? I18n.tr("off") : I18n.tr("clips")
  }

  ModuleHeader {
    visible: root.showHeader && !root.strip
    icon: "content_paste"
    title: I18n.tr("Clipboard")
    StyledText {
      visible: root.shown.length > 0
      text: String(root.shown.length)
      role: "caption"
      tone: "muted"
      Layout.maximumWidth: Widget.textPx(160)
      overflow: "line"
    }
    FlatIconButton {
      visible: ClipboardManager.entries.length > 0
      size: Widget.iconButton
      iconText: "delete_sweep"
      iconColor: root.confirmClear ? Style.inkError.icon : Style.textMuted
      kind: root.confirmClear ? "dangerPrimary" : "text"
      tooltipText: root.confirmClear ? I18n.tr("Click again to clear (pins stay)") : I18n.tr("Clear the history")
      onClicked: {
        if (root.confirmClear)
          ClipboardManager.clear();
        root.confirmClear = !root.confirmClear;
      }
    }
  }

  StyledTextEntry {
    id: field
    visible: root.showSearch && !root.off && !root.missing
    Layout.fillWidth: true
    Layout.preferredHeight: Widget.height
    placeholderText: I18n.tr("Search the clipboard")
    clearable: true
    escapeClears: true
    input.wrapMode: Text.NoWrap
    onAccepted: {
      if (root.clips.length > 0)
        root.copy(root.clips[0]);
    }
  }

  // Off, no clipboard here, or nothing (that matches) yet
  Item {
    visible: !root.strip && (root.off || root.missing || root.clips.length === 0)
    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.preferredHeight: root.embedded ? -1 : Appearance.fontSize * 8
    EmptyState {
      anchors.centerIn: parent
      maxWidth: parent.width
      availableHeight: parent.height
      icon: root.off ? "content_paste_off" : root.query !== "" ? "search_off" : "content_paste"
      text: root.off ? I18n.tr("Clipboard history is off (Launcher settings)") : root.missing ? I18n.tr("This compositor offers no clipboard control") : root.query !== "" ? I18n.tr("No matches") : I18n.tr("Copy something and it shows up here")
    }
  }

  GridView {
    id: list
    ScrollIndicator.vertical: StyledScrollIndicator {}

    visible: !root.strip && !root.off && !root.missing && root.clips.length > 0
    Layout.fillWidth: true
    Layout.fillHeight: root.embedded
    Layout.preferredHeight: root.embedded ? -1 : Math.min(contentHeight, Appearance.fontSize * 22)
    clip: true
    cellWidth: width / root.columns
    cellHeight: root.rowHeight + 2
    boundsBehavior: Flickable.StopAtBounds
    model: root.clips.length

    delegate: ItemRow {
      id: row
      required property int index
      width: GridView.view.cellWidth - (root.columns > 1 ? Widget.spacing / 2 : 0)
      height: root.rowHeight
      readonly property var entry: root.clips[index] ?? ({
          "id": "",
          "text": ""
        })
      readonly property bool pinned: ClipboardManager.isPinned(row.entry)
      icon: root.copiedId === row.entry.id ? "check" : row.entry.pinned ? "keep" : ClipboardManager.isImage(row.entry) ? "image" : "content_paste"
      image: row.entry.image ?? ""
      marked: row.entry.pinned === true || root.copiedId === row.entry.id
      title: row.titleLines > 1 ? root.previewOf(row.entry) : ClipboardManager.labelOf(row.entry)
      titleLines: ClipboardManager.isImage(row.entry) ? 1 : root.titleLines
      subtitle: [row.entry.pinned ? I18n.tr("Pinned") : "", ClipboardManager.detailOf(row.entry)].filter(part => part !== "").join(" · ")
      onActivated: root.copy(row.entry)

      FlatIconButton {
        visible: ClipboardManager.canPin(row.entry)
        size: Widget.iconButton
        iconText: row.pinned ? "keep_off" : "keep"
        iconColor: row.pinned ? Style.accent : Style.textMuted
        tooltipText: row.pinned ? I18n.tr("Unpin") : I18n.tr("Pin")
        onClicked: ClipboardManager.togglePin(row.entry)
      }
      FlatIconButton {
        size: Widget.iconButton
        iconText: "delete"
        tooltipText: row.entry.pinned ? I18n.tr("Unpin") : I18n.tr("Remove")
        onClicked: {
          if (row.entry.pinned)
            ClipboardManager.unpin(row.entry);
          else
            ClipboardManager.remove(row.entry);
        }
      }
    }
  }

  // A short card: the newest clip
  RowLayout {
    visible: root.strip
    Layout.fillWidth: true
    Layout.fillHeight: true
    spacing: Widget.spacing

    StyledIcon {
      text: root.copiedId !== "" ? "check" : "content_paste"
      size: "md"
      tone: "accent"
    }
    StyledLabel {
      Layout.fillWidth: true
      text: root.off ? I18n.tr("Clipboard history is off") : root.newest ? ClipboardManager.labelOf(root.newest) : I18n.tr("Nothing copied yet")
      tone: root.newest && !root.off ? "text" : "muted"
      overflow: "line"
    }
    FlatIconButton {
      visible: root.newest !== null && !root.off
      size: Widget.iconButton
      iconText: "content_copy"
      tooltipText: I18n.tr("Copy")
      onClicked: root.copy(root.newest)
    }
  }
}
