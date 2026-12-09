pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services.ui
import qs.components.methods
import qs.components.reusable
import qs.components.forms
import qs.components.views.base

// Bar editor, the widget column (docked, left) under the board (BarBoardLayout): the
// selected widget's options and sizing, as the running bars report it, as three
// cards widgetCards splits (SchemaLayout: options, popout, Sizing) in two
// newspaper columns (GroupColumns, as ElementInspector's) under a
// header (what it is, where it sits, its links, Duplicate, Remove); while none
// is selected, the bar's fit problems (BarFitStatus, as the board's status
// line) and under them "Select a widget", placed as every pane's empty state
// (PaneEmptyState). The sheet scrolls it. Their x-showIf
// reads the selected bar's look as `$bar.<key>` and the widget's own
// `$widget.opensOwnPopout` as context.
ColumnLayout {
  id: root

  required property var dragLayer
  // Hands the board its keys back after a fit row's widget button selects
  property var returnKeys: () => {}
  // The column's visible height (its sheet's body), which the nothing-selected
  // state fills
  property real availableHeight: 0

  readonly property var selection: BarManager.selectedWidget
  readonly property var widget: BarManager.selectedWidgetConfig()
  // A new form per widget (KeyedLoader)
  readonly property string selectionKey: root.widget ? [BarManager.selectedBarIndex, root.selection.zone, root.selection.index, root.widget.type].join(":") : ""
  // The selected bar's running copies, the screens where one hides the
  // widget for want of room, and how one sizes it (null when none shows it)
  readonly property var reports: BarManager.liveReports()
  readonly property var crowdedOn: root.reports.filter(report => (report.hidden[root.selection.zone] ?? []).includes(root.selection.index)).map(report => report.screen)
  readonly property var measure: root.reports.map(report => report.selected).find(m => m !== null) ?? null

  // How the widget sizes itself, from its policy (BarWidgetHost)
  function sizingText(measure) {
    if (!measure)
      return BarsConfig.widgetLayoutSchema.description ? I18n.tr(BarsConfig.widgetLayoutSchema.description) : "";
    if (measure.policy === "fixed")
      return I18n.tr("A fixed {0} px long.", measure.preferred + measure.insets);
    if (measure.policy === "elastic")
      return I18n.tr("Up to {0} px long, shrinking to {1} px when the bar is crowded; {2} px now.", measure.preferred + measure.insets, measure.minimum + measure.insets, measure.size);
    return I18n.tr("As long as its content: {0} px now.", measure.size);
  }

  spacing: Style.cardGap

  // The nothing-selected state
  ColumnLayout {
    visible: root.widget === null
    Layout.fillWidth: true
    Layout.preferredHeight: Math.max(root.availableHeight, implicitHeight)
    spacing: Style.cardGap

    BarFitStatus {
      Layout.fillWidth: true
      dragLayer: root.dragLayer
      returnKeys: root.returnKeys
    }

    Item {
      Layout.fillWidth: true
      Layout.fillHeight: true
      Layout.minimumHeight: emptyState.implicitHeight + Style.space4

      PaneEmptyState {
        id: emptyState
        icon: "touch_app"
        text: I18n.tr("Select a widget")
      }
    }
  }

  KeyedLoader {
    id: editorLoader
    visible: root.widget !== null
    Layout.fillWidth: true
    Layout.preferredHeight: editorLoader.childrenRect.height
    key: root.selectionKey
    sourceComponent: editor
  }

  Component {
    id: editor

    ColumnLayout {
      id: editorRoot

      readonly property string zone: root.selection.zone
      readonly property int index: root.selection.index
      readonly property var widget: root.widget ?? ({})
      readonly property bool hidden: editorRoot.widget.visible === false
      readonly property var typeInfo: root.dragLayer.typeInfo(editorRoot.widget.type)
      readonly property var propertiesSchema: editorRoot.typeInfo?.propertiesSchema ?? ({})
      readonly property var propertiesOrder: editorRoot.typeInfo?.propertiesOrder ?? []
      // Card 1's keys (all but `popout`) and card 2's (`popout` only)
      readonly property var optionsSchema: SchemaLayout.widgetCards(editorRoot.propertiesSchema).options
      readonly property var popoutSchema: SchemaLayout.widgetCards(editorRoot.propertiesSchema).popout
      // It shrinks when crowded (`x-elastic`), so it takes a minimum and
      // maximum length
      readonly property bool elastic: editorRoot.typeInfo?.elastic ?? false
      // What its popout's Size rows come to. No fit: that is worked out
      // each time the popout opens, from what it holds and its screen
      readonly property SizingNote popoutNote: SizingNote {
        own: editorRoot.widget.properties?.popout?.sizing ?? null
      }

      width: parent?.width ?? 0
      spacing: Style.cardGap

      InspectorHeader {
        icon: root.dragLayer.icon(editorRoot.widget.type)
        title: root.dragLayer.widgetLabel(editorRoot.widget)
        subtitle: {
          const parts = [I18n.tr("{0} section, position {1}", root.dragLayer.zoneLabel(editorRoot.zone), editorRoot.index + 1)];
          if (editorRoot.hidden)
            parts.push(I18n.tr("hidden on the bar"));
          else if (root.crowdedOn.length > 0)
            parts.push(I18n.tr("no room for it on {0}", root.crowdedOn.join(", ")));
          return parts.join(" · ");
        }
        showsLinks: opensLink.available || typeLinks.shows || styleLink.available
        // What it opens, then where its feature is set (the type's `x-link`),
        // then where every bar's widget look is set (the bar's own, if it
        // takes one, is in the bar's Style groups)
        links: [
          SettingsLink {
            id: opensLink
            widget: editorRoot.widget
          },
          FieldLinks {
            id: typeLinks
            links: editorRoot.typeInfo?.link
          },
          SettingsLink {
            id: styleLink
            setting: "Bars.style"
            text: I18n.tr("Bar widget look")
            icon: "palette"
          }
        ]
        canDuplicate: true
        onDuplicate: BarManager.duplicateWidget(editorRoot.zone, editorRoot.index)
        canRemove: true
        onRemove: BarManager.removeWidget(editorRoot.zone, editorRoot.index)

        // The state toggle, ahead of the standard actions
        SquareIconButton {
          kind: editorRoot.hidden ? "primary" : "tonal"
          iconText: editorRoot.hidden ? "visibility_off" : "visibility"
          tooltipText: I18n.tr(editorRoot.hidden ? "Hidden on the bar: click to show it" : "Hide it on the bar, keeping its settings")
          onClicked: BarManager.setWidgetVisible(editorRoot.zone, editorRoot.index, editorRoot.hidden)
        }
      }

      // Its options, its popout's, then sizing, in two newspaper columns
      GroupColumns {
        Layout.fillWidth: true

        OptionsCard {
          part: "options"
          host: editorRoot
        }

        OptionsCard {
          part: "popout"
          host: editorRoot
        }

        FieldGroup {
          Layout.fillWidth: true
          title: I18n.tr(BarsConfig.widgetLayoutSchema.title)
          description: root.sizingText(root.measure)

          // The rows get `first` from the card's FormColumn: the minimum and
          // maximum only for an elastic widget, the priority always
          Repeater {
            // A fixed model: one built from the widget would be rebuilt
            // by every edit, dropping a field mid-step. The minimum and
            // maximum only for an elastic widget.
            model: ["maxSize", "minSize", "priority"]

            delegate: LayoutOverrideField {
              required property string modelData
              required property int index
              key: modelData
              shown: editorRoot.elastic || modelData === "priority"
              // An override starts at what the bar uses now, a size
              // without its insets (which maxSize and minSize don't count)
              initial: {
                if (modelData === "priority")
                  return root.measure?.priority ?? BarManager.priorityOf(editorRoot.widget);
                if (!root.measure)
                  return modelData === "maxSize" ? 100 : 0;
                return Math.max(0, root.measure[modelData === "maxSize" ? "preferred" : "minimum"]);
              }
              fieldSchema: BarsConfig.widgetLayoutSchema.properties?.[modelData] ?? ({})
              value: editorRoot.widget.layout?.[modelData]
              onEdited: value => BarManager.updateWidgetLayout(editorRoot.zone, editorRoot.index, modelData, value)
            }
          }
        }
      }
    }
  }

  // One of the widget's options cards (part: "options" or "popout") of the
  // editor `host`, whose fields it reads (an inline component's scope is the
  // document's, so it can't name editorRoot)
  component OptionsCard: OptionsGroup {
    required property string part
    required property var host

    Layout.fillWidth: true
    propertiesSchema: part === "popout" ? host.popoutSchema : host.optionsSchema
    // The Popout card is titled (and folds) by the popout part's own title
    title: part === "popout" ? I18n.tr(host.popoutSchema.popout?.title ?? "") : ""
    order: host.propertiesOrder
    numberMode: "stepper"
    pairs: true
    values: host.widget.properties ?? ({})
    // `$widget.opensOwnPopout`: whether its own popout opens (not a menu
    // in its place), for the popout's x-enabledIf
    context: Object.assign({}, BarsConfig.lookContext(BarManager.selectedBar()), {
      "$widget.opensOwnPopout": MenusConfig.opensOwnPopout(host.widget.properties)
    })
    emptyText: part === "popout" ? "" : I18n.tr("This widget has no options")
    changedAt: path => BarManager.widgetPropertyChanged(host.zone, host.index, path)
    // An edge menu picker (its popout's menu, a Button's click
    // menu) can open a new menu, made and saved at once
    fieldAction: (path, schema) => schema?.["x-options"] === "menus" ? {
        "text": I18n.tr("New menu…"),
        "icon": "add",
        "run": () => OverlayManager.newMenuFor(host.zone, host.index, path)
      } : null
    fieldNote: path => path[0] === "popout" ? host.popoutNote.noteFor(path) : ""
    onEdited: (path, value) => BarManager.updateWidgetProperty(host.zone, host.index, path[0], value)
    onDiscardAt: path => BarManager.discardWidgetProperty(host.zone, host.index, path)
  }
}
