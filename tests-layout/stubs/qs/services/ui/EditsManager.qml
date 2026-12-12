pragma Singleton
import QtQuick

// Stand-in for the shell's EditsManager in the layout harness: the number
// field tells it about typing and ScrollMemory asks where a list was left;
// here that does nothing (every list starts at the top); a case sets
// `typingField`/`typingWindow` to stand for typed text, which commitTyping() commits.
QtObject {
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

  function setPreviewPick(value) {
    previewPick = value;
  }

  function setPreviewsFolded(value) {
    previewsFolded = value;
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
