pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.config
import qs.services.core
import qs.services.compositor
import qs.services.system
import qs.services.ui
import qs.services.apps
import qs.components.methods
import qs.components.reusable

// One row of a schema-driven form: picks the control for the row's schema
// type (or a list editor for an array of objects), hidden while its
// `x-showIf` doesn't hold (one marked `x-keepsPlace` greyed instead,
// saying why on hover, in a form with `keepsPlace`). `form` provides valueAt(path) and edit(path, value)
// (SchemaPropertiesForm, SettingRows, or the settings page's
// SettingsContent).
// Use it for a schema row, not its controls (SchemaSwitch, SchemaNumberField,
// SchemaComboBox, SchemaToggle, ChoiceTiles, SchemaTextField,
// SchemaObjectArray), unless one is needed alone.
Loader {
  id: root

  required property var row
  required property var form
  // Shown after the field's label (SettingsField's unsaved dot and reset)
  property Component headerExtra: null
  // Shown under the field's description, read with its label: the host's `x-link` line
  property Component headerBelow: null

  readonly property var fieldSchema: row.schema ?? ({})
  readonly property var current: form?.valueAt(row.path)
  // Null on a setting marked `x-inherit`: it follows another, shown here
  readonly property bool inheriting: root.current === null && !!fieldSchema["x-inherit"]
  // A row may relabel its field (`x-card.perField`'s, whose card carries
  // the title and description)
  readonly property string label: row.label ?? row.title
  readonly property string description: {
    const own = row.description ?? fieldSchema.description ?? "";
    // I18n.tr("Follows {0} until set.")
    const follows = root.inheriting ? I18n.tr("Follows {0} until set.", I18n.tr(SettingsManager.schemaAt(fieldSchema["x-inherit"].split("."))?.title ?? fieldSchema["x-inherit"])) : "";
    const notes = [root.disabledNote, follows].filter(note => note !== "").join("\n");
    if (notes === "")
      return own;
    return own !== "" ? notes + "\n" + I18n.tr(own) : notes;
  }
  // What the field refers to (`x-ref`: "specialWorkspace"), or "" while its
  // `when` doesn't hold: a dropdown of those that exist, which also takes
  // typed text. A field with an `x-options` of its own keeps that control: the
  // ref then only says where the id is used.
  readonly property string refKind: SchemaLayout.refKind(fieldSchema, root._valueOf)
  readonly property bool isColor: fieldSchema["x-options"] === "colors"
  // `x-enumShowIf` hides options whose condition doesn't hold (the current
  // value stays listed)
  readonly property var options: {
    const all = SettingsManager.optionsFor(fieldSchema);
    const conditions = fieldSchema["x-enumShowIf"];
    if (!all || !conditions)
      return all;
    return all.filter(value => value === root.current || SchemaLayout.showIfHolds(conditions[value], root._valueOf));
  }
  // Labels shown for option values (`x-enumLabels`, or language names)
  readonly property var optionLabels: {
    if (fieldSchema["x-options"] === "languages")
      return I18n.languages.reduce((labels, l) => {
        labels[l.code] = l.name;
        return labels;
      }, {});
    // A region by its own name and country ("Deutsch · Deutschland")
    if (fieldSchema["x-options"] === "regions")
      return DateFormats.regions.reduce((labels, code) => {
        const locale = Qt.locale(code);
        labels[code] = I18n.tr("{0} · {1}", locale.nativeLanguageName, locale.nativeTerritoryName);
        return labels;
      }, {
        "": I18n.tr(fieldSchema["x-emptyLabel"] ?? "Same as the language")
      });
    // A menu by its name and placement ("Tools · Free"); the value stays
    // its id
    if (fieldSchema["x-options"] === "menus")
      return MenusConfig.menus.reduce((labels, menu) => {
        labels[menu.id] = I18n.tr("{0} · {1}", menu.name || menu.id, I18n.tr(MenusConfig.placementLabels[menu.placement] ?? menu.placement));
        return labels;
      }, {
        "": I18n.tr(fieldSchema["x-emptyLabel"] ?? "None")
      });
    if (fieldSchema["x-options"] === "customWidgets")
      return CustomWidgetsConfig.items.reduce((labels, item) => {
        labels[item.id] = item.name || item.id;
        return labels;
      }, {});
    if (fieldSchema.items?.["x-options"] === "marketSymbols")
      return MarketsConfig.symbols.reduce((labels, item) => {
        labels[item.id] = item.label || item.symbol || item.id;
        return labels;
      }, {});
    if (fieldSchema["x-options"] === "overlayPages")
      return OverlayConfig.views.reduce((labels, view, index) => {
        const key = OverlayConfig.pageKey(view);
        if (key !== "")
          labels[key] = OverlayConfig.viewLabel(view, index);
        return labels;
      }, {});
    // An empty monitor is the primary one, except in the primary monitor's
    // own field (`x-emptyLabel`). I18n.tr("First screen")
    if (fieldSchema["x-options"] === "screens")
      return {
        "": I18n.tr(fieldSchema["x-emptyLabel"] ?? "Primary monitor"),
        "*": I18n.tr("All monitors")
      };
    if (fieldSchema["x-options"] === "notes")
      return {
        "": I18n.tr("Last opened")
      };
    // I18n.tr("The first calendar")
    if ((fieldSchema["x-options"] ?? fieldSchema.items?.["x-options"]) === "calendars")
      return CalendarManager.calendars.reduce((labels, calendar) => {
        labels[calendar.id] = CalendarConfig.accounts.length > 1 ? I18n.tr("{0} · {1}", calendar.name, calendar.accountName) : calendar.name;
        return labels;
      }, {
        "": I18n.tr(fieldSchema["x-emptyLabel"] ?? "The first calendar")
      });
    // Schema labels are English, translated like titles; `x-emptyLabel`
    // names an empty value (a color picked automatically: I18n.tr("Auto"))
    // An enum value without a label shows as words (Utils.enumLabel)
    const values = fieldSchema.enum ?? fieldSchema.items?.enum ?? [];
    const labels = Object.assign(Array.prototype.reduce.call(values, (out, value) => {
      out[value] = Utils.enumLabel(value);
      return out;
    }, {}), fieldSchema.items?.["x-enumLabels"] ?? {}, fieldSchema["x-enumLabels"] ?? {});
    if (fieldSchema["x-emptyLabel"])
      labels[""] = fieldSchema["x-emptyLabel"];
    const out = Object.keys(labels).reduce((out, value) => {
      out[value] = I18n.tr(labels[value]);
      return out;
    }, {});
    // A color without Auto marks its default, listed first
    if (root.isColor && !fieldSchema["x-emptyLabel"] && fieldSchema.default)
      out[fieldSchema.default] = I18n.tr("{0} (default)", fieldSchema.default);
    return out;
  }

  // A sibling key of this row's path (dotted, or climbing with `../`:
  // SchemaLayout.keyPath), or a `/`-rooted config path, or a `$` key from
  // the form's `context`, for `x-showIf` and `x-enumShowIf`, in any form
  function _valueOf(key) {
    return root._valueFrom(root.row.path.slice(0, -1), key);
  }

  function _valueFrom(parent, key) {
    if (key.startsWith("/"))
      return SettingsManager.configValueAt(key.slice(1));
    if (key.startsWith("$"))
      return root.form?.context?.[key];
    return root.form?.valueAt(SchemaLayout.keyPath(parent, key));
  }

  // `x-showIf` (a group row's object's own), and those of the objects the
  // row is inside (`groupShowIf`), checked against _valueOf
  // and `x-hintedIf` (SchemaLayout.hintedHides: hidden where the compositor
  // can't do it and the backend names nothing that can)
  readonly property bool shown: (root._conditionsHold || root.placeKept) && !SchemaLayout.hintedHides(fieldSchema["x-hintedIf"], root._valueOf, capability => CompositorManager.unsupportedHint(capability))
  readonly property bool _conditionsHold: SchemaLayout.showIfHolds(row.kind === "group" ? row.showIf : fieldSchema["x-showIf"], root._valueOf) && (row.groupShowIf ?? []).every(outer => SchemaLayout.showIfHolds(outer.condition, key => root._valueFrom(outer.path, key)))

  // In a form keeping its main rows in place (`keepsPlace`: the Bar style
  // block, so they never move under the pointer), a field marked
  // `x-keepsPlace` whose `x-showIf` fails is greyed and not editable
  // instead of hidden, saying why on hover: its `x-tileHint` (a string, or
  // its map's "*"), else generically. Any other field hides as anywhere
  readonly property bool placeKept: root.form?.keepsPlace === true && row.kind !== "group" && fieldSchema["x-keepsPlace"] === true && !root._conditionsHold
  readonly property string placeKeptReason: {
    if (!root.placeKept)
      return "";
    const own = SchemaLayout.tileHint(fieldSchema);
    return own !== "" ? I18n.tr(own) : I18n.tr("Doesn't apply here");
  }

  // `x-enabledIf` (as x-showIf; the row's own, then the objects it is
  // inside, `groupEnabledIf`), or a shown `x-hintedIf`: while it doesn't
  // hold the row is greyed out, its value kept, and says why
  // (`x-disabledNote`, else what the compositor can't do and what can,
  // CompositorManager.unsupportedNote). Only a row shown on its own says
  // the compositor's reason: one shown by a sibling (a part's fields, under
  // its switch) is greyed with it, without repeating it; an
  // `x-disabledNote` is always said.
  readonly property string _ownBlockedBy: SchemaLayout.failingKey(fieldSchema["x-enabledIf"], root._valueOf) || SchemaLayout.failingKey(fieldSchema["x-hintedIf"], root._valueOf)
  // The first object the row is inside that greys it: { key, note }
  readonly property var _groupBlock: {
    for (const outer of row.groupEnabledIf ?? []) {
      const key = SchemaLayout.failingKey(outer.condition, k => root._valueFrom(outer.path, k));
      if (key !== "")
        return {
          "key": key,
          "note": outer.note
        };
    }
    return null;
  }
  readonly property string _blockedBy: root._ownBlockedBy || (root._groupBlock?.key ?? "")
  readonly property bool allowed: _blockedBy === ""
  // I18n.tr("{0} only.")
  readonly property string disabledNote: {
    if (root.allowed)
      return "";
    // false: none (the section's intro says why)
    const own = root._ownBlockedBy !== "" ? (fieldSchema["x-disabledNote"] ?? "") : (root._groupBlock.note ?? "");
    if (own === false)
      return "";
    if (own !== "")
      return I18n.tr(own);
    // (A field one compositor alone has says so even under its part's
    // switch: the switch itself isn't greyed out for it)
    if (SchemaLayout.followsSibling(root.fieldSchema) && _blockedBy !== "/$compositor")
      return "";
    if (_blockedBy.startsWith("/$supports."))
      return CompositorManager.unsupportedNote(_blockedBy.slice("/$supports.".length));
    if (_blockedBy === "/$compositor")
      return I18n.tr("{0} only.", CompositorManager.nameOf(String(fieldSchema["x-enabledIf"]["/$compositor"])));
    return "";
  }

  visible: shown
  enabled: allowed
  opacity: allowed && !placeKept ? 1 : Style.opacityDisabled

  // Whether the row's whole area acts (FormRow.hoverable): a switch (also an
  // automatic number's), a toggle, the icon field's Icon/Text/Both switch
  // (only when it shows) or a dropdown, while it can be used
  readonly property bool hoverable: root.allowed && !root.placeKept && (root.sourceComponent === switchField || root.sourceComponent === autoSpinField || root.sourceComponent === comboField || root.sourceComponent === toggleField || (root.sourceComponent === iconField && (root.fieldSchema["x-iconText"]?.mode ?? "") !== ""))

  // Whether the row tints under the pointer (FormRow.tinted): every
  // setting, while it can be used, but a group heading (no setting) and a
  // list of objects, whose items' own rows tint
  readonly property bool tinted: row.kind !== "group" && root.sourceComponent !== arrayField && root.allowed && !root.placeKept

  // The narrowest the control stays usable in (FieldFit.least; 0: a control
  // that isn't a FieldLine), for a pair's halves (SchemaPropertiesForm)
  readonly property real leastWidth: root.item?.leastWidth ?? 0

  // What is wrong with the value, { level, text } or null (SchemaFormRow
  // draws it, FieldProblem): a picker marked `x-mustExist` naming nothing
  // or something off (SchemaLayout.optionProblem), else the control's own
  // (IconEntry's, SchemaTextField's Browse)
  readonly property var problem: {
    const kind = root.fieldSchema["x-mustExist"] ? SchemaLayout.optionProblem(root.current, SettingsManager.optionsFor(root.fieldSchema), SettingsManager.optionsFor(root.fieldSchema, true)) : "";
    if (kind === "missing")
      return {
        "level": "error",
        "text": I18n.tr("{0} no longer exists.", root.current)
      };
    if (kind === "off")
      return {
        "level": "error",
        "text": I18n.tr("{0} isn't enabled.", root.current)
      };
    return root.item?.problem ?? null;
  }

  // A click on the row outside its control (FormRow.rowClicked): the
  // control does what its own click does
  function rowClicked() {
    if (root.hoverable && root.item && typeof root.item.activate === "function")
      root.item.activate();
  }

  // Kept in place, greyed: the control can't be used, but the row still
  // takes the hover that shows why
  Binding {
    target: root.item
    property: "enabled"
    value: false
    when: root.placeKept && root.item !== null
  }

  HoverHandler {
    id: keptHover
    enabled: root.placeKeptReason !== ""
  }

  LazyLoader {
    active: keptHover.hovered && root.placeKeptReason !== ""
    StyledToolTip {
      target: root
      text: root.placeKeptReason
    }
  }

  Layout.fillWidth: true

  function commit(value) {
    // Arrays (a string list) are new each time: compare their contents
    const same = Array.isArray(value) ? JSON.stringify(value) === JSON.stringify(root.current) : value === root.current;
    // A typed number commits as it loses focus, which can be as its form
    // is torn down
    if (!same && root.form)
      root.form.edit(root.row.path, value);
  }

  // A text or number box's keystroke, for a form with `typed` (the
  // settings page) to hold as unsaved without applying it. Others apply
  // it on commit (the box shows Save meanwhile: EditsManager.holdTyping)
  function type(value) {
    if (root.form && typeof root.form.typed === "function")
      root.form.typed(root.row.path, value);
  }

  // A typed commit (Enter, focus loss, Save): always passed on, since
  // `typed` may have put the value in already
  function commitTyped(value) {
    if (root.form)
      root.form.edit(root.row.path, value);
  }

  // Array rows: every edit commits a modified copy of the whole array
  function _arrayCopy() {
    return Utils.clone(root.current ?? []);
  }

  function addItem() {
    const items = _arrayCopy();
    items.push(SchemaValidation.newItem(root.fieldSchema.items, items, ConfigManager.configSchema));
    root.commit(items);
  }

  function removeItem(index) {
    const items = _arrayCopy();
    items.splice(index, 1);
    root.commit(items);
  }

  function moveItem(from, to) {
    const items = _arrayCopy();
    items.splice(to, 0, items.splice(from, 1)[0]);
    root.commit(items);
  }

  function editItem(index, key, value) {
    const items = _arrayCopy();
    items[index][key] = value;
    root.commit(items);
  }

  sourceComponent: {
    if (row.kind === "group")
      return groupHeader;
    if (row.kind === "array")
      return arrayField;
    // Shown, not edited, whatever its type
    if (fieldSchema["x-control"] === "readonly")
      return readonlyField;
    switch (fieldSchema.type) {
    case "array":
      // The ids of something defined elsewhere (`x-ref`); an `x-options` of
      // the items wins
      if (root.refKind !== "" && !fieldSchema.items?.["x-options"])
        return refChipsField;
      // Strings only: from a fixed set (chips), or free text (a monitor
      // list too: its names may be of monitors not plugged in)
      if (fieldSchema.items?.enum && fieldSchema["x-ordered"])
        return orderedChipsField;
      return fieldSchema.items?.enum || ["marketSymbols", "calendars"].includes(fieldSchema.items?.["x-options"]) ? chipsField : stringListField;
    case "boolean":
      return switchField;
    case "integer":
      return fieldSchema["x-auto"] ? autoSpinField : spinField;
    case "number":
      return decimalField;
    default:
      // The id of something defined elsewhere (`x-ref`); an `x-options` wins
      if (root.refKind !== "" && !fieldSchema["x-options"])
        return refField;
      // A long list (`x-control: "search"`) is typed into to filter it
      if (root.options && fieldSchema["x-control"] === "search")
        return searchField;
      if (fieldSchema["x-control"] === "icon")
        return iconField;
      // Every option as a tile (`x-control: "tiles"`)
      if (root._allOptions?.length > 0 && fieldSchema["x-control"] === "tiles")
        return tilesField;
      // Two or three values toggled between (`x-control: "toggle"`)
      if (root.options?.length >= 2 && root.options.length <= 3 && fieldSchema["x-control"] === "toggle")
        return toggleField;
      return root.options ? comboField : textField;
    }
  }

  Component {
    id: groupHeader
    ColumnLayout {
      spacing: Widget.px(2)
      StyledText {
        text: I18n.tr(root.label)
        role: "label"
        tone: "accent"
        topPadding: Widget.spacing
      }
      Loader {
        Layout.fillWidth: true
        Layout.topMargin: Widget.spacing / 2
        active: root.headerBelow !== null
        visible: item?.shows === true
        sourceComponent: root.headerBelow
      }
    }
  }

  Component {
    id: switchField
    SchemaSwitch {
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      checked: root.current === true
      onToggled: value => root.commit(value)
    }
  }

  Component {
    id: spinField
    SchemaNumberField {
      label: root.label
      description: root.description
      currentConfigValue: root.current ?? SettingsManager.inheritedValue(root.fieldSchema) ?? 0
      minimum: root.fieldSchema.minimum ?? 0
      maximum: root.fieldSchema.maximum ?? 9999
      stepSize: root.fieldSchema.multipleOf ?? 1
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      unit: root.fieldSchema["x-unit"] ?? ""
      unitScale: SchemaLayout.unitScale(unit)
      mode: root.form?.numberMode || (root.fieldSchema["x-control"] ?? "auto")
      onValueTyped: value => root.type(value)
      onCommitted: (value, typed) => typed ? root.commitTyped(value) : root.commit(value)
    }
  }

  // An integer with an automatic value (`x-auto`: { value, start }): a
  // switch for setting it by hand, then the number. Turning it on starts
  // at `start`; off stores `value`, which may be null (validation lets a
  // null automatic value through, as an inheriting one's).
  Component {
    id: autoSpinField
    AutoNumberField {
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      fieldSchema: root.fieldSchema
      current: root.current
      // (While the row is torn down its schema can go first)
      auto: root.fieldSchema["x-auto"] ?? ({
          "value": 0,
          "start": 0
        })
      numberMode: root.form?.numberMode ?? ""
      onTyped: value => root.type(value)
      onCommitted: (value, typed) => typed ? root.commitTyped(value) : root.commit(value)
    }
  }

  // A value shown, not edited (`x-control: "readonly"`), with a copy button
  Component {
    id: readonlyField
    RowLayout {
      spacing: Widget.spacing
      FieldHeader {
        label: root.label
        description: root.description
        trailing: root.headerExtra
        below: root.headerBelow
        // Centred on a control taller than it (a label alone)
        Layout.alignment: Qt.AlignVCenter
      }
      StyledLabel {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        horizontalAlignment: Text.AlignRight
        text: String(root.current ?? "")
        overflow: "line"
        tone: "muted"
      }
      SquareIconButton {
        Layout.alignment: Qt.AlignVCenter
        iconText: "content_copy"
        tooltipText: I18n.tr("Copy")
        onClicked: ClipboardManager.copyText(String(root.current ?? ""))
      }
    }
  }

  Component {
    id: toggleField
    SchemaToggle {
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      options: root.options
      optionLabels: root.optionLabels
      // (An inheriting one shows the value it follows)
      currentValue: root.current ?? SettingsManager.inheritedValue(root.fieldSchema) ?? ""
      onPicked: value => root.commit(value)
    }
  }

  // An enum as tiles (`x-control: "tiles"`): every option, one whose
  // `x-enumShowIf` fails greyed and saying why on hover (its `x-tileHint`,
  // else generically), each drawn over the preview the form gives this
  // field (its `tilePreview` hook: { component, properties }), if any
  readonly property var _allOptions: fieldSchema["x-control"] === "tiles" ? SettingsManager.optionsFor(fieldSchema) : null
  readonly property var _tilePreview: {
    const hook = root.form?.tilePreview ?? null;
    return hook ? hook(root.row.path) : null;
  }
  Component {
    id: tilesField
    ColumnLayout {
      spacing: Widget.spacing
      FieldHeader {
        label: root.label
        description: root.description
        trailing: root.headerExtra
        below: root.headerBelow
      }
      ChoiceTiles {
        Layout.fillWidth: true
        options: SchemaLayout.tileOptions(root.fieldSchema, root._allOptions, root._valueOf).map(option => ({
              "value": option.value,
              "label": root.optionLabels[option.value] ?? String(option.value),
              "disabledReason": option.hint === null ? "" : option.hint !== "" ? I18n.tr(option.hint) : I18n.tr("Doesn't apply here")
            }))
        preview: root._tilePreview?.component ?? null
        previewProperties: root._tilePreview?.properties ?? ({})
        // (An inheriting one shows the value it follows)
        value: root.current ?? SettingsManager.inheritedValue(root.fieldSchema) ?? ""
        onPicked: value => root.commit(value)
      }
    }
  }

  Component {
    id: comboField
    SchemaComboBox {
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      options: root.options
      optionLabels: root.optionLabels
      swatches: root.isColor
      currentValue: root.current ?? ""
      onSelectionChanged: value => root.commit(value)
    }
  }

  Component {
    id: searchField
    ColumnLayout {
      spacing: Widget.spacing
      FieldHeader {
        label: root.label
        description: root.description
        trailing: root.headerExtra
        below: root.headerBelow
      }
      StyledComboEntry {
        Layout.fillWidth: true
        editable: true
        placeholderText: root.optionLabels[""] ?? ""
        options: root.options.map(value => ({
              "value": value,
              "label": root.optionLabels[value] ?? value
            }))
        value: root.current ?? ""
        // Only what's listed: anything else typed shows the value again
        onPicked: value => {
          if (root.options.includes(value))
            root.commit(value);
        }
      }
    }
  }

  // A field that refers to something defined elsewhere (`x-ref`): the ones
  // that exist to pick from, or a new valid id typed (RefEntry)
  Component {
    id: refField
    ColumnLayout {
      spacing: Widget.spacing
      FieldHeader {
        label: root.label
        description: root.description
        trailing: root.headerExtra
        below: root.headerBelow
      }
      RefEntry {
        Layout.fillWidth: true
        kind: root.refKind
        value: root.current ?? ""
        onCommitted: value => root.commit(value)
      }
    }
  }

  // An array of ids of something defined elsewhere (`x-ref`): chips and a
  // picker of the others (PickedChips)
  Component {
    id: refChipsField
    PickedChips {
      addMode: "picker"
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      // The only kind-specific text
      addText: I18n.tr("Add shortcut")
      value: root.current ?? []
      options: SettingsManager.refOptions(root.refKind)
      labels: SettingsManager.refLabels(root.refKind)
      icons: SettingsManager.refIcons(root.refKind)
      onEdited: value => root.commit(value)
    }
  }

  // An icon (`x-control: "icon"`): a Material Symbols name picked from
  // the bundled font's (IconManager), searched by name and tag, or any
  // text typed or pasted (a Nerd Font glyph), which StyledIcon draws in the
  // text font. The field leads with the icon itself, only when the value
  // draws as one (a name the font has, or a single glyph): longer text in
  // the icon's room would run over the typed words. With `x-iconText`
  // ({ mode, text }: sibling keys), the row also has a text box for the
  // `text` sibling, and an Icon / Text / Both switch at its right sets the
  // `mode` sibling: the icon box shows for Icon and Both, the text box
  // for Text and Both. A click on the row off its boxes and switch cycles
  // the mode
  Component {
    id: iconField
    FieldLine {
      id: iconColumn
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      // The mode switch on the label's line (under it when it doesn't fit),
      // the boxes at full width under them
      kind: iconColumn.modeKey !== "" ? "fixed" : "block"
      controlLeast: modeToggle.implicitWidth
      hasControl: iconColumn.modeKey !== ""
      bodyShown: true
      readonly property string value: root.current ?? ""
      readonly property var iconText: root.fieldSchema["x-iconText"] ?? null
      readonly property string modeKey: iconColumn.iconText?.mode ?? ""
      readonly property string textKey: iconColumn.iconText?.text ?? ""
      // "icon", "text" or "both" (without a mode key: both with a text key, else just "icon")
      readonly property string mode: iconColumn.modeKey !== "" ? (root._valueOf(iconColumn.modeKey) ?? "icon") : iconColumn.textKey !== "" ? "both" : "icon"
      readonly property bool showsIcon: iconColumn.mode !== "text"
      readonly property bool showsText: iconColumn.textKey !== "" && iconColumn.mode !== "icon"
      // The icon box's, while it shows (SchemaFormRow draws it)
      readonly property var problem: iconColumn.showsIcon ? iconEntry.problem : null

      // A sibling's path, for the form's edits
      function siblingPath(key) {
        return SchemaLayout.keyPath(root.row.path.slice(0, -1), key);
      }

      readonly property var modes: ["icon", "text", "both"]

      // What a click on the row off the boxes and switch does (FormRow's
      // rowClicked): the next mode, like SchemaToggle.activate
      function activate() {
        if (iconColumn.modeKey === "" || !root.form)
          return;
        const index = Math.max(0, iconColumn.modes.indexOf(iconColumn.mode));
        root.form.edit(iconColumn.siblingPath(iconColumn.modeKey), iconColumn.modes[(index + 1) % iconColumn.modes.length]);
      }

      StyledToggle {
        id: modeToggle
        visible: iconColumn.modeKey !== ""
        // Under the label: the segments share the width
        Layout.fillWidth: iconColumn.fit.fill
        options: iconColumn.modes
        labels: ({
            "icon": I18n.tr("Icon"),
            "text": I18n.tr("Text"),
            "both": I18n.tr("Both")
          })
        value: iconColumn.mode
        onPicked: value => {
          if (root.form && value !== iconColumn.mode)
            root.form.edit(iconColumn.siblingPath(iconColumn.modeKey), value);
        }
      }

      body: RowLayout {
        Layout.fillWidth: true
        spacing: Widget.spacing

        // Sharing the row evenly with the text box when both show
        IconEntry {
          id: iconEntry
          Layout.fillWidth: true
          Layout.preferredWidth: 1
          Layout.alignment: Qt.AlignTop
          visible: iconColumn.showsIcon
          value: iconColumn.value
          onPicked: value => root.commit(value)
        }

        // Built only with `x-iconText` (and kept while hidden, so a mode
        // switch doesn't drop what's being typed)
        Loader {
          Layout.fillWidth: true
          Layout.preferredWidth: 1
          visible: iconColumn.showsText
          active: iconColumn.textKey !== ""
          sourceComponent: SchemaTextField {
            label: ""
            placeholderText: I18n.tr("Text")
            currentConfigValue: root._valueOf(iconColumn.textKey) ?? ""
            onValueTyped: value => {
              if (root.form && typeof root.form.typed === "function")
                root.form.typed(iconColumn.siblingPath(iconColumn.textKey), value);
            }
            onValueEdited: value => {
              if (root.form)
                root.form.edit(iconColumn.siblingPath(iconColumn.textKey), value);
            }
          }
        }
      }
    }
  }

  Component {
    id: arrayField
    SchemaObjectArray {
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      items: root.current ?? []
      itemDelegate: Component {
        SchemaArrayItem {
          itemSchema: root.fieldSchema.items
          numberMode: root.form?.numberMode ?? ""
          onItemEdited: (index, key, value) => root.editItem(index, key, value)
        }
      }
      onItemAdded: root.addItem()
      onItemRemoved: index => root.removeItem(index)
      onItemMoved: (from, to) => root.moveItem(from, to)
    }
  }

  Component {
    id: textField
    SchemaTextField {
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      multiline: root.fieldSchema["x-multiline"] === true
      // What the empty text means (x-emptyLabel), shown while it is empty
      placeholderText: I18n.tr(root.fieldSchema["x-emptyLabel"] ?? "")
      browse: root.fieldSchema["x-control"] === "folder" ? "folder" : ""
      // Text that doesn't match yet (a half-typed time) isn't committed
      pattern: root.fieldSchema.pattern ?? null
      suggestions: SettingsManager.suggestionsFor(root.fieldSchema)
      currentConfigValue: root.current ?? ""
      onValueTyped: value => root.type(value)
      onValueEdited: value => root.commitTyped(value)
    }
  }

  // A decimal (`type: number`, a holding of 0.5 coins): typed, committed as
  // a number within the schema's bounds (empty: the minimum)
  function _decimal(text) {
    const value = parseFloat(text);
    const lowest = fieldSchema.minimum ?? -Infinity;
    return isNaN(value) ? (fieldSchema.minimum ?? 0) : Math.min(fieldSchema.maximum ?? Infinity, Math.max(lowest, value));
  }
  Component {
    id: decimalField
    SchemaTextField {
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      beside: true
      pattern: "^-?[0-9]*[.]?[0-9]*$"
      currentConfigValue: root.current === undefined || root.current === null ? "" : String(root.current)
      onValueTyped: value => root.type(root._decimal(value))
      onValueEdited: value => root.commitTyped(root._decimal(value))
    }
  }

  // An array of strings from `items.enum` (or the `marketSymbols` or `calendars` list):
  // one toggle chip per option (with its `x-enumIcons` icon), committed in
  // the options' order
  readonly property var _chipOptions: fieldSchema.type !== "array" ? [] : SettingsManager.optionsFor(fieldSchema.items) ?? []
  // An option's chip icon (`x-enumIcons`, on the array or its items)
  readonly property var _chipIcons: Object.assign({}, fieldSchema.items?.["x-enumIcons"] ?? {}, fieldSchema["x-enumIcons"] ?? {})
  Component {
    id: chipsField
    ColumnLayout {
      spacing: Widget.spacing
      FieldHeader {
        label: root.label
        description: root.description
        trailing: root.headerExtra
        below: root.headerBelow
      }
      Flow {
        Layout.fillWidth: true
        spacing: Widget.spacing / 2
        Repeater {
          model: root._chipOptions
          ToggleChip {
            id: chip
            required property string modelData
            readonly property bool selected: (root.current ?? []).includes(chip.modelData)
            iconText: root._chipIcons[chip.modelData] ?? ""
            text: root.optionLabels[chip.modelData] ?? I18n.tr(chip.modelData)
            checked: chip.selected
            onToggled: {
              const current = root.current ?? [];
              const next = chip.selected ? current.filter(v => v !== chip.modelData) : current.concat([chip.modelData]);
              root.commit(root._chipOptions.filter(v => next.includes(v)));
            }
          }
        }
      }
    }
  }

  // Chips whose order counts (`x-ordered`): dragged into place
  Component {
    id: orderedChipsField
    PickedChips {
      ordered: true
      translate: true
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      value: root.current ?? []
      options: root._chipOptions
      labels: root.optionLabels
      icons: root._chipIcons
      groups: Object.assign({}, root.fieldSchema.items?.["x-enumGroups"] ?? {}, root.fieldSchema["x-enumGroups"] ?? {})
      onEdited: value => root.commit(value)
    }
  }

  // A free array of strings, edited as a comma-separated list
  Component {
    id: stringListField
    SchemaTextField {
      label: root.label
      description: root.description
      headerExtra: root.headerExtra
      headerBelow: root.headerBelow
      suggestions: SettingsManager.suggestionsFor(root.fieldSchema)
      commaList: true
      currentConfigValue: (root.current ?? []).join(", ")
      function listOf(value) {
        return value.split(",").map(v => v.trim()).filter(v => v !== "");
      }
      onValueTyped: value => root.type(listOf(value))
      onValueEdited: value => root.commitTyped(listOf(value))
    }
  }
}
