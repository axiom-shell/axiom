pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services.core
import qs.components.methods

// A Loader built a moment after it's created, from BuildQueueManager's
// queue, then faded in: a tool page's sections, cards and long lists, so the
// page shows at once and fills in over the next frames instead of building
// everything in the frame it opens. Lay it out as its content (Layout.*
// on it; it takes the item's implicit size) and hand the content its data
// from the loader's own properties (a Repeater's `required` ones go on the
// loader). It only streams while its page is first being built (the
// nearest ancestor's `buildStreaming`, BaseView's) or, with `always`, whenever
// it's made: otherwise, or with `stream: false`, it builds at once, as a
// plain Loader. A streamed item fades in and slides up into place; the
// slide is a Translate (never the loader's own `y`, which its layout or a
// caller owns). Give it a size (e.g. Layout.preferredWidth) where the page's
// box mustn't change size as it fills in; it sizes the item to its own when
// the item has one. It is hidden, so a layout gives its room back, while
// `wanted` is off or its item says `allHidden` (a FieldGroup with every row
// hidden). `wanted: false` is for content shown only in some mode
// (Keybinds' keyboard reference, the editing inspector), with the mode's own
// condition, never `visible`: an item on a hidden neighbour page is not
// `visible`, so `wanted: visible` would build it only once on screen and drop
// it whenever the page slides away. `rise: false` fades only: the settings
// cards and SchemaPropertiesForm fields set it, since a category switch
// slides the whole page in and two motions made it jitter (the sidebar and
// page entrances keep the rise); the slide's Translate and its animation are
// made only for a loader that rises, so a fade-only loader costs ~25 % less
// to build. Something drawn outside the loader that enters with its item
// reads `opacity` and `riseOffset`. Anything can be loaded, a Popup included:
// it is parented to the loader, so put the loader where the popup's x/y are
// measured from; call into it as `(loader.item as Type)?.fn()`. Ids inside it
// are out of reach from outside: something the page calls by id or reads
// through an alias stays outside; stream its insides instead (MonthGrid streams its day
// cells, GridCanvas its tiles). `focusItem()` gives the item the keys, once
// built when called before.
Loader {
  id: root

  property bool stream: true
  // Streams whenever it's made, not just while its page is first being
  // built (e.g. the cards of a settings category switched to)
  property bool always: false
  // What a build taking over a frame is logged as (`--debug`)
  property string label: ""
  // Off: not built (or unbuilt) even once its turn has come, as `active`
  property bool wanted: true
  // Off: it only fades in, without sliding up (the settings cards and their
  // fields, which sit on a page that slides in itself)
  property bool rise: true
  // Its build goes ahead of every other queued one (the settings sidebar,
  // which otherwise arrives after all the cards)
  property bool buildFirst: false

  // Streamed with `always` and still filling in (until the queue drains):
  // the loaders inside it stream too, so a settings card switched to fills
  // in field by field, its lists' rows included, instead of building them
  // all in the frame the card arrives
  property bool streamsInside: false

  // A relay: the walks of the texts it builds stop here
  readonly property var inkHostAbove: InkHost.find(root.parent)
  readonly property real drawnZoom: TextRender.zoomAt(root.parent)

  // focusItem() came before the item was built: it takes the keys once built
  property bool _focusOnLoad: false
  property bool _granted: false
  property bool _streamed: false
  // The item has been shown (after its stagger)
  property bool _entered: false
  // The slide's distance left
  property real _enter: 0
  // The slide's distance left, in px: how far below its place the item is
  // drawn now (0 once risen, or for a loader that doesn't rise)
  readonly property real riseOffset: Math.round(root._enter)
  property SequentialAnimation _riseAnim: null
  active: root._granted && root.wanted
  visible: root.wanted && !root._allHiddenOf(root.item)
  opacity: !root._streamed || root._entered ? 1 : 0

  Glide on opacity {
    enabled: root._streamed
  }

  onLoaded: {
    if (root._focusOnLoad) {
      root._focusOnLoad = false;
      (root.item as Item)?.forceActiveFocus();
    }
  }
  onWantedChanged: {
    if (!root.wanted)
      root._focusOnLoad = false;
  }

  // The item (an Item) takes the keys: at once if built, else once built; dropped if `wanted` goes off first
  function focusItem() {
    if (root.item)
      (root.item as Item)?.forceActiveFocus();
    else
      root._focusOnLoad = true;
  }

  onItemChanged: {
    if (root.item === null) {
      root._entered = false;
      root._enter = 0;
    } else if (root._streamed && !root._entered) {
      // The slide is built only when used: a loader that only fades (most of
      // them) has none
      if (root.rise) {
        if (root._riseAnim === null) {
          root.transform = [slideComp.createObject(root)];
          root._riseAnim = riseComp.createObject(root);
        }
        root._enter = Style.enterOffset;
        root._riseAnim.restart();
      } else {
        root._entered = true;
      }
    }
  }

  // The slide: a Translate, made for a loader that rises
  Component {
    id: slideComp

    Translate {
      y: root.riseOffset
    }
  }

  // The item shown and the slide's run
  Component {
    id: riseComp

    SequentialAnimation {
      ScriptAction {
        script: root._entered = true
      }
      NumberAnimation {
        target: root
        property: "_enter"
        to: 0
        duration: Appearance.animNormal
        easing.type: Appearance.easing
      }
    }
  }

  // Whether the loaded item says every row it holds is hidden (a FieldGroup's
  // `allHidden`); null while unwanted or not yet built (untyped, as _flagOf)
  function _allHiddenOf(item) {
    return item?.allHidden === true;
  }

  // (untyped: qmllint knows only Item's members)
  function _flagOf(host) {
    return host.buildStreaming === true;
  }

  // Whether the page it's on is still being built (no such page: yes), or
  // a loader around it streaming with `always` is
  function _pageStreaming() {
    for (let item = root.parent; item; item = item.parent) {
      if ((item as StreamedLoader)?.streamsInside)
        return true;
      if ("buildStreaming" in item)
        return root._flagOf(item);
    }
    return true;
  }

  Component.onCompleted: {
    if (root.stream && (root.always || root._pageStreaming())) {
      root._streamed = true;
      root.streamsInside = root.always;
      BuildQueueManager.request(root, () => root._granted = true, root.label, root.buildFirst);
    } else {
      root._granted = true;
    }
  }
  Component.onDestruction: BuildQueueManager.cancel(root)

  Connections {
    target: BuildQueueManager
    enabled: root.streamsInside
    function onPendingChanged() {
      if (BuildQueueManager.pending === 0 && root._granted)
        root.streamsInside = false;
    }
  }
}
