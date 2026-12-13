pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.compositor
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.content.parts
import qs.components.views.base
import qs.components.views.Layouts

// The body of Settings › Window rules (SettingsDetail hosts it): the rules in
// priority order (dragged to reorder, the higher one wins), a rule edited in
// the sheet beside its row, the built-in switches in a sheet, and Apply to
// open windows. Edits go through WindowRulesManager.editor's draft and reach
// the compositor when saved.
FocusScope {
  id: root

  readonly property var editor: WindowRulesManager.editor

  // This screen's card grid (OverlayGrid): read for `windowed`
  property var grid

  // The contract's input, unread here
  property bool settingsLinks: true

  readonly property bool dirty: root.editor.isDirty

  // The built-in switches that are on
  readonly property int switchesOn: Object.values(root.editor.switches).filter(value => value === true || value?.enabled === true).length
  // The built-in switches' problems (rule "")
  readonly property int switchProblems: WindowRuleIssues.of(root.editor.report, "").length

  function save() {
    root.editor.save();
  }

  function reset() {
    root.editor.reset();
  }

  // A row is clicked by a TapHandler, which takes no focus, and the rule's
  // sheet never takes the keys: the body holds them while it shows (unless a
  // row or the body already has them), so Escape reaches the sheet before the
  // detail
  function _takeFocus() {
    if (inspectorHost.key === "rule" && !root.activeFocus)
      root.forceActiveFocus();
  }

  Component.onCompleted: {
    root.editor.ensureLoaded();
    root.editor.acquire(root);
    root._takeFocus();
  }
  Component.onDestruction: root.editor.release(root)

  // Escape closes an open sheet; with none open it goes on to the detail
  Keys.onEscapePressed: event => inspectorHost.takeEscape(event)

  Connections {
    target: inspectorHost
    function onKeyChanged() {
      root._takeFocus();
    }
  }

  ColumnLayout {
    anchors.fill: parent
    spacing: Widget.spacing

    ToolBar {
      Layout.bottomMargin: Widget.spacing
      leading: [
        StyledTextButton {
          // In a Settings window the focused window is Settings itself
          visible: !(root.grid?.windowed ?? false)
          implicitHeight: Widget.height
          iconText: "select_window"
          text: I18n.tr("New from focused window")
          tooltipText: I18n.tr("Make a rule for the focused window")
          onClicked: WindowRulesManager.newFromFocused()
        }
      ]
      trailing: [
        StyledTextButton {
          id: switchesButton
          implicitHeight: Widget.height
          iconText: "settings"
          text: I18n.tr("Built-in rules ({0})", root.switchesOn)
          onClicked: SettingsManager.page.openInspector("switches")
        },
        IssueIcon {
          visible: root.switchProblems > 0
          level: "error"
          size: "sm"
          tip: I18n.tr("{0} problems", root.switchProblems)
        },
        // Applies the saved rules, so it waits for the draft to be saved. The
        // button stays hoverable while it waits, to say why
        StyledTextButton {
          readonly property bool ready: WindowRulesManager.state?.running === true && !root.dirty

          implicitHeight: Widget.height
          opacity: ready ? 1 : Style.opacityDisabled
          iconText: "select_window"
          text: I18n.tr("Apply to open windows")
          tooltipText: root.dirty ? I18n.tr("Save your changes first.") : I18n.tr("Moves the open windows as your saved rules say.")
          onClicked: {
            if (ready)
              WindowRulesManager.applyNow();
          }
        }
      ]
    }

    CardScroll {
      id: listScroll
      Layout.fillWidth: true
      Layout.fillHeight: true
      // The sheet sits beside the selected row: the list leaves its width free
      Layout.maximumWidth: root.width - inspectorHost.maxWidth - Widget.spacing * 2

      ListSection {
        title: I18n.tr("Your rules")
        count: root.editor.rules.length
        hint: I18n.tr("Drag to order: when two rules set the same thing, the higher one wins.")

        // Carries the rows
        InlineDragLayer {
          id: carrier
          accepts: (target, drag) => target.takes(drag)
          onDropped: (drag, target, index) => target.dropRequested(drag, index)
        }

        EntryListTarget {
          id: ruleList
          dragLayer: carrier
          moveKind: "window-rule-move"
          count: root.editor.rules.length
          onDropRequested: (drag, index) => root.editor.move(drag.index, index)

          Repeater {
            model: ruleList.count

            EntryListRow {
              id: ruleRow
              readonly property var item: root.editor.rules[ruleRow.index] ?? ({})
              readonly property int problems: WindowRuleIssues.of(root.editor.report, ruleRow.item.id).length

              list: ruleList
              icon: ruleRow.item.icon || "select_window"
              label: ruleRow.item.name || ruleRow.item.id || ""
              selected: root.editor.selectedIndex === ruleRow.index
              dimmed: ruleRow.item.enabled === false
              changed: root.editor.changed(ruleRow.index)
              issue: ruleRow.problems > 0 ? "error" : ""
              issueTip: I18n.tr("{0} problems", ruleRow.problems)
              onClicked: root.editor.editRule(ruleRow.index)
              canDuplicate: true
              duplicateTooltip: I18n.tr("Copy this rule")
              canRemove: true
              removeTooltip: I18n.tr("Remove this rule")
              onDuplicated: root.editor.duplicate(ruleRow.index)
              onRemoveRequested: root.editor.remove(ruleRow.index)

              badges: [
                StyledText {
                  // How many open windows its conditions match now, on or off
                  readonly property int open: root.editor.openCount(ruleRow.index)
                  visible: open > 0
                  text: I18n.tr("{0} open", open)
                  role: "caption"
                  textColor: ruleRow.inkMuted
                }
              ]

              RowAction {
                row: ruleRow
                iconText: ruleRow.item.enabled === false ? "toggle_off" : "toggle_on"
                lit: ruleRow.item.enabled !== false
                tooltipText: ruleRow.item.enabled === false ? I18n.tr("Turn on") : I18n.tr("Turn off")
                onClicked: root.editor.setEnabled(ruleRow.index, ruleRow.item.enabled === false)
              }
            }
          }
        }

        EmptyState {
          visible: root.editor.rules.length === 0
          Layout.alignment: Qt.AlignHCenter
          icon: "select_window"
          text: I18n.tr("No rules yet.")
        }

        AddEntryButton {
          text: I18n.tr("New rule")
          onClicked: root.editor.add()
        }
      }

      ScrollMemory {
        flickable: listScroll.flickable as Flickable
        key: "WindowRules/list"
      }
    }
  }

  // The sheet over the list (InspectorHost: key, Close, focus, Escape); the
  // bodies below are its
  InspectorHost {
    id: inspectorHost
    page: SettingsManager.page
    // At most 0.6 of the body, so the list beside it keeps a width (a large
    // text size in a narrow window)
    maxWidth: Math.min(Widget.textPx(340), Math.round(root.width * 0.6))
    selectionTarget: "rule"
    hasSelection: root.editor.selected !== null
    returnKeys: () => root.forceActiveFocus()
    bodies: ({
        "rule": ruleBody,
        "switches": switchesBody
      })
    title: inspectorHost.key === "rule" ? I18n.tr("Rule") : I18n.tr("Built-in rules")
    icon: inspectorHost.key === "rule" ? "select_window" : "settings"
    scrollKey: inspectorHost.key === "rule" ? "WindowRules/" + root.editor.selectedId : "WindowRules/switches"
    // A rule's: beside its row; the switches': flush right, under the button
    anchorRect: inspectorHost.key === "rule" ? ruleList.mapToItem(root, Qt.rect(0, root.editor.selectedIndex * ruleList.rowStep, ruleList.width, ruleList.rowHeight)) : Qt.rect(root.width, switchesButton.mapToItem(root, 0, switchesButton.height).y + Widget.spacing, 0, 0)
  }

  Component {
    id: ruleBody

    ColumnLayout {
      width: parent?.width ?? 0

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
        onRemove: root.editor.remove(root.editor.selectedIndex)

        StyledIconButton {
          kind: header.on ? "primary" : "tonal"
          iconText: header.on ? "toggle_on" : "toggle_off"
          tooltipText: header.on ? I18n.tr("Turn off") : I18n.tr("Turn on")
          onClicked: root.editor.setEnabled(root.editor.selectedIndex, !header.on)
        }
      }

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
    }
  }

  Component {
    id: switchesBody

    SwitchesGroup {
      width: parent?.width ?? 0
    }
  }
}
