pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.core
import qs.services.apps
import qs.components.methods
import qs.components.reusable
import qs.components.forms
import qs.components.views.base

// Custom widgets page, Module tab (in the inspector sheet): the selected
// element's settings: its name and when it is shown (Visible,
// one row), its text fields (Shows: a ValueField per slot of its kind), the
// actions it runs and when they can (Enabled), its colours (a ColorField
// each) and its look (the rest of its kind's options,
// CustomWidgetsConfig.elementKinds). The cards it shows are
// `CustomWidgetData.cardsOf(kind)` (each card's `visible` reads its key there:
// a new card needs one), which also sets the sheet's width: two columns
// (GroupColumns) for more than one card, else one; the header above and "More
// in Help" under them are full width.
ColumnLayout {
  id: root

  // The ElementEditorLayout holding it (its `copyTargets`)
  required property var dragLayer
  readonly property var editor: CustomWidgetsManager.editor
  readonly property var grid: root.editor.elements
  readonly property var element: root.editor.element
  readonly property var kind: CustomWidgetsConfig.elementKind(root.element?.type ?? "")
  readonly property var cards: CustomWidgetData.cardsOf(root.kind)
  readonly property string elementKey: root.element ? root.editor.selectedId + "/" + root.editor.viewIndex + "/" + root.element.id : ""

  // The titles of an element's triggers ("On press", "On change"…): every
  // kind's `run` has the base's
  readonly property var triggerTitles: {
    const defs = ConfigManager.configSchema.definitions;
    const first = defs.CustomElement.oneOf[0].$ref.replace("#/definitions/", "");
    return defs[first].properties.run.properties;
  }
  // What the previewed sample makes of one of the element's text fields ("" unbound)
  function readBind(slot) {
    const binding = root.element?.bind?.[slot] ?? "";
    return binding && root.editor.previewFields ? CustomWidgetData.asText(CustomWidgetData.elementValue(root.editor.previewFields, binding)) : "";
  }

  // The name "New action…" gives an action made for this element: its name,
  // else its label, else its kind
  readonly property string actionName: root.element?.name || root.readBind("label") || I18n.tr(root.kind?.label ?? "")
  // What {value} reads as in the previewed sample, for the Runs line under a trigger
  readonly property string valueText: root.readBind("value")

  // The keys a colour rule or Visible can read: the output's paths, for a
  // List the keys of its rows (a rule reads each row's own item, and the
  // row's `state`)
  readonly property var colorKeys: {
    if (root.element?.type !== "List")
      return root.editor.bindPaths.map(p => p.path);
    const fields = root.editor.previewFields;
    const rows = CustomWidgetData.rows(root.element.bind?.items ? CustomWidgetData.elementValue(fields, root.element.bind.items) : fields?.sample?.items, root.element.options?.row);
    const keys = Object.keys(rows.find(row => row.raw !== null && typeof row.raw === "object")?.raw ?? ({}));
    return keys.includes("state") ? keys : ["state"].concat(keys);
  }

  // A slot's title in the Shows group. The names are the kinds' slots:
  // I18n.tr("Text") I18n.tr("Value") I18n.tr("Unit") I18n.tr("Label") I18n.tr("Icon")
  // I18n.tr("Badge") I18n.tr("Items") I18n.tr("Image") I18n.tr("State") I18n.tr("Min")
  // I18n.tr("Max") I18n.tr("Placeholder") I18n.tr("Enabled") I18n.tr("Second value")
  function slotTitle(name) {
    const titles = {
      "text": I18n.tr("Text"),
      "value": I18n.tr("Value"),
      "value2": I18n.tr("Second value"),
      "unit": I18n.tr("Unit"),
      "label": I18n.tr("Label"),
      "icon": I18n.tr("Icon"),
      "badge": I18n.tr("Badge"),
      "items": I18n.tr("Items"),
      "image": I18n.tr("Image"),
      "state": I18n.tr("State"),
      "min": I18n.tr("Min"),
      "max": I18n.tr("Max"),
      "placeholder": I18n.tr("Placeholder")
    };
    return titles[name] ?? name;
  }

  // What an empty slot means. Most fall back to the output's own key; a
  // Button's label to its action's name; a Button's
  // icon and value, a Toggle's label and an Entry's placeholder are empty
  function slotPlaceholder(name) {
    const type = root.element?.type ?? "";
    if (type === "Button")
      return name === "label" ? I18n.tr("The action's name") : "";
    if (type === "Entry" || (type === "Toggle" && name === "label"))
      return "";
    return I18n.tr("The output's own");
  }

  // The tests a Visible or Enabled condition offers: the rule tests, then
  // has a value / is empty and is on / is off (CustomWidgetData.holds)
  readonly property var conditionTests: root.editor.ruleTests.concat([
    {
      "value": "set",
      "label": I18n.tr("has a value")
    },
    {
      "value": "unset",
      "label": I18n.tr("is empty")
    },
    {
      "value": "on",
      "label": I18n.tr("is on")
    },
    {
      "value": "off",
      "label": I18n.tr("is off")
    }
  ])

  spacing: Style.cardGap

  // The selected element, rebuilt per element
  KeyedLoader {
    id: selected
    Layout.fillWidth: true
    Layout.preferredHeight: selected.childrenRect.height
    key: root.elementKey

    sourceComponent: ColumnLayout {
      width: selected.width
      spacing: Style.cardGap

      InspectorHeader {
        icon: root.kind?.icon ?? "widgets"
        title: I18n.tr(root.kind?.label ?? root.element?.type ?? "")
        // In grid units, as the canvas sizes it
        subtitle: root.element ? I18n.tr("{0} × {1}", root.element.place.w / CustomWidgetData.subCells, root.element.place.h / CustomWidgetData.subCells) : ""

        canDuplicate: true
        duplicateTooltip: I18n.tr("Copy this element")
        canRemove: true
        removeTooltip: I18n.tr("Remove this element")
        onDuplicate: root.grid.duplicateModule(root.grid.selected)
        onRemove: root.grid.removeModule(root.grid.selected)

        // Copy to another screen (the screens it can go to: the layout's menu)
        StyledIconButton {
          id: copyButton
          visible: root.dragLayer.copyTargets.length > 0
          iconText: "move_item"
          tooltipText: I18n.tr("Copy to screen")
          onClicked: copyMenu.openAt(copyButton, 0, copyButton.height)

          StyledContextMenu {
            id: copyMenu
            parent: root
            items: root.dragLayer.copyTargets
            onTriggered: id => root.editor.copyElementToView(Number(id.slice(3)))
          }
        }
      }

      // The cards flow into newspaper columns, as the tool pages' groups do
      GroupColumns {
        Layout.fillWidth: true

        FieldGroup {
          Layout.fillWidth: true
          title: I18n.tr("General")

          FormColumn {
            Layout.fillWidth: true

            // Shown on the canvas: empty, the kind
            FieldRow {
              label: I18n.tr("Name")

              CommitEntry {
                Layout.fillWidth: true
                placeholderText: I18n.tr(root.kind?.label ?? "")
                value: root.element?.name ?? ""
                live: true
                onEdited: text => root.editor.setElement(["name"], text)
              }
            }

            // One row: Always, or When a value in the output holds
            ConditionRows {
              label: I18n.tr("Visible")
              description: I18n.tr("Show it only while a value in the output holds.")
              value: root.element?.showWhen ?? ({})
              keys: root.colorKeys
              tests: root.conditionTests
              write: (field, value) => root.editor.setElement(["showWhen", field], value)
            }
          }
        }

        FieldGroup {
          visible: root.cards.includes("shows")
          Layout.fillWidth: true
          title: I18n.tr("Shows")
          headerExtras: TipIcon {
            text: "help"
            tip: I18n.tr("Type text, or insert {a value}.")
          }

          FormColumn {
            Layout.fillWidth: true

            // By count over the kind's slots
            Repeater {
              model: (root.kind?.slots ?? [])

              ValueField {
                id: field
                required property string modelData
                required property int index
                Layout.fillWidth: true
                slot: field.modelData
                label: root.slotTitle(field.modelData)
                placeholder: root.slotPlaceholder(field.modelData)
              }
            }
          }
        }

        FieldGroup {
          visible: root.cards.includes("runs")
          Layout.fillWidth: true
          title: I18n.tr("Runs")
          headerExtras: TipIcon {
            text: "help"
            tip: I18n.tr("Never on the lock screen.")
          }

          FormColumn {
            Layout.fillWidth: true

            Repeater {
              model: root.kind?.actions ?? []

              TriggerField {
                id: trigger
                required property string modelData
                required property int index
                label: root.triggerTitles[trigger.modelData].title
                current: root.element?.run?.[trigger.modelData] ?? ""
                newName: root.actionName
                valueText: root.valueText
                ownValue: root.element?.type !== "Button"
                writeRun: value => root.editor.setElement(["run", trigger.modelData], value)
                arg: root.element?.args?.[trigger.modelData] ?? ""
                writeArg: value => root.editor.setElement(["args", trigger.modelData], value)
              }
            }

            ConditionRows {
              label: I18n.tr("Enabled")
              value: root.element?.enabledWhen ?? ({})
              keys: root.colorKeys
              tests: root.conditionTests
              whenTest: "on"
              write: (field, value) => root.editor.setElement(["enabledWhen", field], value)
            }
          }
        }

        FieldGroup {
          visible: root.cards.includes("colors")
          Layout.fillWidth: true
          title: I18n.tr("Colors")
          headerExtras: TipIcon {
            text: "help"
            tip: I18n.tr("Pick a color, or By state… to pick it from a value.")
          }

          FormColumn {
            Layout.fillWidth: true

            // By count over the kind's colours (the schema's)
            Repeater {
              model: root.kind?.colors ?? []

              ColorField {
                id: color
                required property var modelData
                required property int index
                readonly property var schema: root.kind?.options?.[color.modelData.key] ?? ({})
                key: color.modelData.key
                statesKey: color.modelData.statesKey
                label: I18n.tr(color.schema.title ?? "")
                description: color.schema.description ? I18n.tr(color.schema.description) : ""
                emptyLabel: color.schema["x-emptyLabel"] ?? "Auto"
                value: root.element?.options?.[color.key] ?? ""
                statesValue: root.element?.options?.[color.statesKey] ?? ({})
                keys: root.colorKeys
                write: (path, value) => root.editor.setElement(["options"].concat(path), value)
              }
            }
          }
        }

        FieldGroup {
          visible: root.cards.includes("look")
          Layout.fillWidth: true
          title: I18n.tr("Look")

          SchemaPropertiesForm {
            Layout.fillWidth: true
            propertiesSchema: Utils.pick(root.kind?.options ?? ({}), order)
            order: root.kind?.lookOrder ?? []
            values: root.element?.options ?? ({})
            onEdited: (path, value) => root.editor.setElement(["options"].concat(path), value)
            changedAt: path => root.editor.elementChangedAt(["options"].concat(path))
            onDiscardAt: path => root.editor.discardElementAt(["options"].concat(path))
          }
        }
      }

      StyledTextButton {
        Layout.alignment: Qt.AlignRight
        implicitHeight: Widget.height
        kind: "text"
        text: I18n.tr("More in Help")
        onClicked: root.editor.openHelp(root.kind?.help ?? "text")
      }
    }
  }
}
