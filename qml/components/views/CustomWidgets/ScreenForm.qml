pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.apps
import qs.components.reusable
import qs.components.forms

// Custom widgets page, Module tab: the selected screen's form as form rows,
// the screen popdown's body: the screen itself (its name, whether the base
// shows under it), Show when (the key, the test and the values), then a row
// of Duplicate, Move left, Move right and Remove; nothing at all while the
// base is edited. A screen with no condition says only an action shows it
// and offers one that does.
ColumnLayout {
  id: root

  readonly property var editor: CustomWidgetsManager.editor
  readonly property var definition: root.editor.selected
  readonly property var views: root.definition?.module?.views ?? []
  readonly property var view: root.views[root.editor.viewIndex] ?? null
  // Its "Go to" action exists already
  readonly property bool hasGoTo: root.view !== null && (root.definition?.actions?.items ?? []).some(a => a.kind === "axiom" && a.axiom === "screen:" + root.view.id)
  readonly property string formKey: root.view ? root.editor.selectedId + "/" + root.editor.viewIndex : ""
  readonly property var when: root.view?.when ?? ({})
  readonly property bool noKey: (root.when.key ?? "") === ""
  readonly property bool listed: root.when.test === "is" || root.when.test === "isNot"
  // The paths a screen's condition can read, then the failure
  readonly property var keyOptions: [
    {
      "value": "",
      "label": I18n.tr("Only an action")
    },
    {
      "value": "state",
      "label": "state"
    },
    {
      "value": "error",
      "label": I18n.tr("error (the script failed)")
    }
  ].concat(root.editor.bindPaths.filter(p => p.type !== "array" && p.path !== "state").map(p => ({
        "value": p.path,
        "label": p.path
      })))
  // The tests, as the schema names them
  readonly property var testOptions: ["is", "isNot", "set", "unset"].map(value => ({
        "value": value,
        "label": ({
            "is": I18n.tr("Is one of"),
            "isNot": I18n.tr("Is none of"),
            "set": I18n.tr("Is set"),
            "unset": I18n.tr("Is not set")
          })[value]
      }))

  Layout.fillWidth: true
  spacing: Widget.spacing

  // Rebuilt per screen (a form reused for another would write the old values onto it)
  KeyedLoader {
    visible: root.view !== null
    Layout.fillWidth: true
    Layout.preferredHeight: root.view !== null ? childrenRect.height : 0
    key: root.formKey
    sourceComponent: screenGroup

    // The screen itself: its name and whether the base shows under it
    Component {
      id: screenGroup

      FieldGroup {
        id: screen

        // The key it was made for (the loader's model): a flag raised for the
        // next form must not be taken by one that is going
        required property string modelData

        width: parent?.width ?? 0

        // A new screen takes the focus in its Name: a flag, read when the form is built (a counter would reach the form that is going)
        function focusName() {
          // (root is null while the form is torn down with the page)
          if (!root || !root.editor.focusScreenName || screen.modelData !== root.formKey)
            return;
          root.editor.focusScreenName = false;
          nameEntry.input.forceActiveFocus();
          nameEntry.input.selectAll();
        }
        Component.onCompleted: screen.focusName()
        Connections {
          target: root.editor
          function onFocusScreenNameChanged() {
            screen.focusName();
          }
        }

        FormColumn {
          Layout.fillWidth: true

          FieldRow {
            besideLabel: true
            label: I18n.tr("Name")

            CommitEntry {
              id: nameEntry
              Layout.fillWidth: true
              live: true
              value: root.view?.name ?? ""
              onEdited: text => root.editor.setView(["name"], text)
            }
          }

          SwitchRow {
            label: I18n.tr("Show the base elements")
            checked: root.view?.base ?? true
            onToggled: value => root.editor.setView(["base"], value)
          }
        }
      }
    }
  }

  // When it is drawn: "[key] [is one of] [values]"; with no key, what shows
  // it instead
  KeyedLoader {
    visible: root.view !== null
    Layout.fillWidth: true
    Layout.preferredHeight: root.view !== null ? childrenRect.height : 0
    key: root.formKey
    sourceComponent: whenGroup

    Component {
      id: whenGroup

      FieldGroup {
        width: parent?.width ?? 0
        title: I18n.tr("Show when")

        FormColumn {
          Layout.fillWidth: true

          // The key, then the test, one row each (a click on the row off the
          // controls opens the list)
          FieldRow {
            shortControl: true
            label: I18n.tr("Key")
            activates: keyField

            StyledComboEntry {
              id: keyField
              Layout.fillWidth: true
              editable: true
              value: root.when.key ?? ""
              placeholderText: I18n.tr("Only an action")
              options: root.keyOptions
              onPicked: value => root.editor.setViewKey(root.editor.viewIndex, value)
            }
          }

          FieldRow {
            shown: !root.noKey
            shortControl: true
            label: I18n.tr("Test")
            activates: testField

            StyledComboEntry {
              id: testField
              Layout.fillWidth: true
              value: root.when.test ?? "is"
              options: root.testOptions
              onPicked: value => root.editor.setView(["when", "test"], value)
            }
          }

          FieldRow {
            shown: !root.noKey && root.listed
            besideLabel: true
            label: I18n.tr("Values")

            CommitEntry {
              Layout.fillWidth: true
              live: true
              value: (root.when.values ?? []).join(", ")
              placeholderText: root.editor.seenStates.length > 0 ? I18n.tr("e.g. {0}", root.editor.seenStates.slice(0, 2).join(", ")) : I18n.tr("Values, separated by commas")
              onEdited: text => root.editor.setView(["when", "values"], text.split(",").map(v => v.trim()).filter(v => v !== ""))
            }
          }

          // No key: only an action shows it, and the one that does
          FormRow {
            shown: root.noKey
            bodyHeight: actionLine.implicitHeight

            RowLayout {
              id: actionLine
              width: parent.width
              spacing: Widget.spacing

              StyledText {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                text: I18n.tr("Only an action shows it.")
                role: "caption"
                tone: "muted"
                overflow: "wrap"
              }
              // The action it makes is named "Show <screen>"
              StyledTextButton {
                visible: !root.hasGoTo
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: Widget.height
                kind: "text"
                text: I18n.tr("Add a \"Go to\" action")
                onClicked: root.editor.addAction({
                  "name": I18n.tr("Show {0}", root.view?.name || root.view?.id || ""),
                  "kind": "axiom",
                  "axiom": "screen:" + root.view?.id
                })
              }
            }
          }
        }
      }
    }
  }

  // Act on the edited screen; Duplicate selects the copy, Move keeps the moved screen selected, Remove selects the base
  RowLayout {
    visible: root.view !== null
    Layout.fillWidth: true
    spacing: Widget.spacing

    StyledIconButton {
      iconText: "content_copy"
      tooltipText: I18n.tr("Duplicate")
      onClicked: root.editor.duplicateView(root.editor.viewIndex)
    }
    StyledIconButton {
      iconText: "arrow_back"
      tooltipText: I18n.tr("Move left")
      enabled: root.editor.viewIndex > 0
      onClicked: root.editor.moveView(root.editor.viewIndex, root.editor.viewIndex - 1)
    }
    StyledIconButton {
      iconText: "arrow_forward"
      tooltipText: I18n.tr("Move right")
      enabled: root.editor.viewIndex < root.views.length - 1
      onClicked: root.editor.moveView(root.editor.viewIndex, root.editor.viewIndex + 1)
    }
    Item {
      Layout.fillWidth: true
    }
    StyledIconButton {
      kind: "danger"
      iconText: "delete"
      tooltipText: I18n.tr("Remove this screen")
      onClicked: root.editor.removeView(root.editor.viewIndex)
    }
  }
}
