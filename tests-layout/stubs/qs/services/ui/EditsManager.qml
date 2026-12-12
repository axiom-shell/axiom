pragma Singleton
import QtQuick
import qs.config

// Stand-in for the shell's EditsManager in the layout harness: the number
// field tells it about typing and ScrollMemory asks where a list was left;
// here that does nothing (every list starts at the top); a case sets
// `typingField`/`typingWindow` to stand for typed text, which commitTyping() commits.
// A home section's fold is kept in `closedSections`.
QtObject {
  // Drafts with unsaved edits, by name
  property var unsaved: []

  // The editor libraries' A-Z / By category choice
  property bool libraryGrouped: true

  // The module previews' fold and picked size
  property bool previewsFolded: false
  property string previewPick: ""

  // The box holding typed text and its window
  property var typingField: null
  property var typingWindow: null

  function setLibraryGrouped(value) {
    libraryGrouped = value;
  }

  // A library type's shown label and a group's heading: schema keys, through
  // I18n.tr; "Other" for the types in no group
  function libraryLabelOf(type) {
    return I18n.tr(type.label);
  }

  function libraryHeadingOf(name) {
    return name ? I18n.tr(name) : I18n.tr("Other");
  }

  function setPreviewPick(value) {
    previewPick = value;
  }

  function setPreviewsFolded(value) {
    previewsFolded = value;
  }

  // The home sections' fold, kept by id (open until closed)
  property var closedSections: ({})

  function layoutSectionOpen(id) {
    return closedSections[id] !== true;
  }

  function setLayoutSectionOpen(id, open) {
    const next = Object.assign({}, closedSections);
    if (open)
      delete next[id];
    else
      next[id] = true;
    closedSections = next;
  }

  function scrollOf(key) {
    return 0;
  }

  function rememberScroll(key, y) {
  }

  function holdTyping(item, window) {
  }

  function releaseTyping(item) {
  }

  function commitTyping() {
    typingField?.commitTyped();
  }

  function discardTyping(item) {
  }

  function discardTypingIn(item) {
  }
}
