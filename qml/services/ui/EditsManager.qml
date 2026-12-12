pragma Singleton
import QtQuick
import qs.services.core
import qs.services.compositor
import qs.services.apps
import qs.components.methods
import qs.config

// The editors' unsaved edits, by draft, shown on the page that holds it
// (pageOf): which pages hold a dirty draft (the navigator's dots and the
// unsaved-changes strip), and saving or discarding them all at once. Drafts
// survive leaving a page or closing the overlay, so this reminds rather than
// blocks.
//
// Also the text or number box holding typed text not committed yet (only
// the focused one can): its page shows Save at once, and Save / Reset
// commit or drop it first, while it reaches the running shell only on
// Enter or focus loss (a half-typed command or folder never runs).
//
// Also how the editors are laid out, which outlives their pages (saved in
// state/editors.json): whether the libraries group their types, and the
// Keybinds editor's folded sections and the layouts editor's list
// sections (open or closed), whether the Module tab's previews are folded to
// a button and which size chip they last picked, and when each entry of an
// entry page (the custom widgets) was last saved (editTimesOf). And, in
// memory, where each panel was scrolled to (ScrollMemory). And how they
// label them (libraryLabelOf, libraryHeadingOf).
QtObject {
  id: root

  // Drafts with unsaved edits, by name (a page's type; a hand-built Settings
  // category's draft is named as its `detail`, which shows on Settings, pageOf)
  readonly property var unsaved: [
    {
      "type": "Settings",
      "dirty": SettingsManager.dirty
    },
    {
      "type": "Keybinds",
      "dirty": KeybindManager.editor.isDirty
    },
    {
      "type": "Monitors",
      "dirty": MonitorManager.isDirty
    },
    {
      "type": "WindowRules",
      "dirty": WindowRulesManager.editor.isDirty
    },
    {
      "type": "Layouts",
      "dirty": OverlayManager.layoutsDirty || CustomWidgetsManager.editor.dirty
    }
  ].filter(page => page.dirty).map(page => page.type)

  // Pages Save all and Discard all leave alone: Monitors applies with a
  // keep/revert step, so it's saved in Settings › Monitors
  readonly property var separate: ["Monitors"]
  readonly property bool canActOnAll: root.unsaved.some(type => !root.separate.includes(type))

  // The widget and module libraries show their types by group (the
  // schema's `x-libraryGroups`), else by name
  readonly property bool libraryGrouped: root._libraryGrouped
  // The editors' foldable list sections, open or closed by id (SectionFolds:
  // the Layouts home's Overlay pages, Bars, Menus, Screens and Tool pages,
  // Tool pages starting shut; the Keybinds editor's sections as "bind:<section name>")
  readonly property var sectionFolds: root._sectionFolds
  // The Module tab's previews are folded to a small button
  readonly property bool previewsFolded: root._previewsFolded
  // The Layouts editor's Previews card is folded to a small button
  readonly property bool layoutPreviewsFolded: root._layoutPreviewsFolded
  // The size chip picked on the previews, one for every widget: a preview's
  // key, "" = each widget's start size
  readonly property string previewPick: root._previewPick
  property bool _libraryGrouped: false
  property bool _previewsFolded: false
  property bool _layoutPreviewsFolded: false
  property string _previewPick: ""
  property var _sectionFolds: ({})
  // When each entry was last saved, by page type then entry id, in ms since
  // the epoch; in `state/editors.json` as `editTimes`
  property var _editTimes: ({})
  readonly property var _state: StateManager.createStateHandler("editors")

  function setLibraryGrouped(value) {
    root._libraryGrouped = value;
    root._saveState();
  }

  // A library type's shown label and a group's heading: schema keys, through
  // I18n.tr; "Other" for the types in no group
  function libraryLabelOf(type) {
    return I18n.tr(type.label);
  }

  function libraryHeadingOf(name) {
    return name ? I18n.tr(name) : I18n.tr("Other");
  }

  function setPreviewsFolded(value) {
    root._previewsFolded = value;
    root._saveState();
  }

  function setLayoutPreviewsFolded(value) {
    root._layoutPreviewsFolded = value;
    root._saveState();
  }

  function setPreviewPick(value) {
    root._previewPick = value;
    root._saveState();
  }

  // Whether foldable section `id` is open (SectionFolds.isOpen): UI state,
  // not config, kept in `state/editors.json` as `sectionFolds`, an object
  // of section id to boolean of only the sections the user toggled (an old
  // `layoutsFolds` or `keybindsFolded` is read back), so it survives
  // restarts; a section never toggled is open, except Tools
  function layoutSectionOpen(id) {
    return SectionFolds.isOpen(root._sectionFolds, id);
  }

  function setLayoutSectionOpen(id, open) {
    if (root.layoutSectionOpen(id) === open)
      return;
    root._sectionFolds = SectionFolds.withOpen(root._sectionFolds, id, open);
    root._saveState();
  }

  // The Keybinds editor's sections, by section name
  function keybindSectionFolded(section) {
    return !root.layoutSectionOpen("bind:" + section);
  }

  function setKeybindsFolded(section, folded) {
    root.setLayoutSectionOpen("bind:" + section, !folded);
  }

  // Where each scrolling panel was scrolled to, by its ScrollMemory key, so
  // it comes back there when the overlay reopens (its pages are unloaded
  // `keptFor` after it closes). In memory only: a restart starts at the top
  property var _scroll: ({})

  function scrollOf(key) {
    return root._scroll[key] ?? 0;
  }

  // Not a notifying write: nothing binds to it, it's read on restore
  function rememberScroll(key, y) {
    root._scroll[key] = y;
  }

  // Stamps the `edited` entries of a page type now and drops the ids not in
  // `kept` (removed entries), so the saved times don't grow
  function rememberEdits(pageType, edited, kept) {
    const now = Date.now();
    const times = {};
    for (const id of kept)
      if (root._editTimes[pageType]?.[id] !== undefined)
        times[id] = root._editTimes[pageType][id];
    for (const id of edited)
      times[id] = now;
    root._editTimes = Object.assign({}, root._editTimes, {
      [pageType]: times
    });
    root._saveState();
  }

  // Entry id to the ms it was last saved, of the entries saved at least once
  function editTimesOf(pageType) {
    return root._editTimes[pageType] ?? {};
  }

  function _saveState() {
    root._state.save({
      "libraryGrouped": root._libraryGrouped,
      "previewsFolded": root._previewsFolded,
      "layoutPreviewsFolded": root._layoutPreviewsFolded,
      "previewPick": root._previewPick,
      "sectionFolds": root._sectionFolds,
      "editTimes": root._editTimes
    });
  }

  Component.onCompleted: {
    const saved = root._state.load({});
    root._libraryGrouped = saved.libraryGrouped === true;
    root._previewsFolded = saved.previewsFolded === true;
    root._layoutPreviewsFolded = saved.layoutPreviewsFolded === true;
    root._previewPick = saved.previewPick ?? "";
    root._sectionFolds = SectionFolds.fromSaved(saved);
    root._editTimes = saved.editTimes ?? {};
  }

  // The box holding typed text (var: callers use commitTyped() and
  // discardTyped()), and the window it's in, so only that window's Save
  // shows it
  readonly property var typingField: root._typingField
  readonly property var typingWindow: root._typingWindow
  property var _typingField: null
  property var _typingWindow: null

  function holdTyping(field, window) {
    root._typingField = field;
    root._typingWindow = window;
  }

  function releaseTyping(field) {
    if (root._typingField !== field)
      return;
    root._typingField = null;
    root._typingWindow = null;
  }

  // Before a save: the typed text commits (dropped if it isn't valid yet)
  function commitTyping() {
    root._typingField?.commitTyped();
  }

  function discardTyping() {
    root._typingField?.discardTyped();
  }

  // Drops the typed text only if its box is inside `item` (one card's
  // Discard)
  function discardTypingIn(item) {
    for (let each = root._typingField; each; each = each.parent)
      if (each === item) {
        root._typingField.discardTyped();
        return;
      }
  }

  // The page a draft's dot shows on: a hand-built Settings category's draft
  // (named as its `detail`) shows on Settings, any other on its own page
  function pageOf(draft) {
    return SettingsManager.categories.some(c => c.detail === draft) ? "Settings" : draft;
  }

  // The page shows the draft's own Save, so Save all and Discard all leave
  // it to that. On Settings that is one draft: the hand-built category's
  // while its body shows (SettingsManager.shownDetail, a detail open),
  // else Settings' own (the home, a generated category, a search); any
  // other page shows its own draft's
  function ownSaveShown(draft, page) {
    const body = page === "Settings" && SettingsManager.page.detailShown ? SettingsManager.shownDetail : "";
    return root.pageOf(draft) === page && draft === (body !== "" ? body : page);
  }

  function isUnsaved(type) {
    return root.unsaved.some(draft => root.pageOf(draft) === type);
  }

  // Each save merges onto the latest config, so they don't undo each other.
  // A rejected one stays dirty (and listed).
  function saveAll() {
    root.commitTyping();
    if (SettingsManager.dirty)
      SettingsManager.saveChanges();
    if (KeybindManager.editor.isDirty)
      KeybindManager.editor.save();
    if (CustomWidgetsManager.editor.dirty)
      CustomWidgetsManager.editor.save();
    if (WindowRulesManager.editor.isDirty)
      WindowRulesManager.editor.save();
    OverlayManager.saveLayouts();
  }

  function discardAll() {
    root.discardTyping();
    if (SettingsManager.dirty)
      SettingsManager.resetChanges();
    if (KeybindManager.editor.isDirty)
      KeybindManager.editor.reset();
    if (CustomWidgetsManager.editor.dirty)
      CustomWidgetsManager.editor.reset();
    if (WindowRulesManager.editor.isDirty)
      WindowRulesManager.editor.reset();
    OverlayManager.resetLayouts();
  }
}
