import QtQuick
import QtTest
import qs.config
import qs.components.reusable
import qs.components.methods

// PreviewTile's preview look (the layout harness): titles are plain text, a
// caption reserves its lines so tiles in a row stay even, and a click on the
// caption is a click on the tile; `marked` shows the unsaved dot and `dimmed`
// greys the content while clicks still count; a preview fades in without rising;
// `tooltipText` shows on hover, a disabled reason winning.
TestCase {
  id: root

  name: "PreviewTile"
  when: windowShown
  visible: true
  width: 600
  height: 400

  Harness {
    id: harness
  }

  Component {
    id: tileComp

    PreviewTile {
      width: 200
      title: "Name"
      previewHeight: 60
    }
  }

  function init() {
    harness.configure({});
    // Each test's tile starts with the pointer off it (a previous test's mouseMove would leave it over the new tile)
    mouseMove(root, root.width - 2, root.height - 2);
  }

  function findAll(item, pred) {
    const out = [];
    const walk = it => {
      if (pred(it))
        out.push(it);
      for (const child of it.children)
        walk(child);
    };
    walk(item);
    return out;
  }

  function test_titles_are_plain_text() {
    const tile = createTemporaryObject(tileComp, root, {
      "title": "<b>x</b>"
    });
    const labels = findAll(tile, it => it.text === "<b>x</b>");
    verify(labels.length > 0);
    for (const label of labels)
      compare(label.textFormat, Text.PlainText);
  }

  function test_caption_reserves_its_lines() {
    const bare = createTemporaryObject(tileComp, root);
    const short = createTemporaryObject(tileComp, root, {
      "caption": "Short"
    });
    const long = createTemporaryObject(tileComp, root, {
      "caption": "A long caption that wraps over a good many lines in a narrow tile, well past two"
    });
    verify(short.implicitHeight > bare.implicitHeight, "the caption adds its lines");
    compare(short.implicitHeight, long.implicitHeight, "tiles in a row stay even");
    compare(long.captionRoom, short.captionRoom);
  }

  function test_click_on_the_caption_clicks_the_tile() {
    const tile = createTemporaryObject(tileComp, root, {
      "caption": "Caption"
    });
    waitForRendering(tile);
    let clicks = 0;
    tile.clicked.connect(() => clicks++);
    mouseClick(tile, tile.width / 2, tile.height - 4);
    compare(clicks, 1);
  }

  function dotsOf(tile) {
    return findAll(tile, it => it.objectName === "unsavedDot");
  }

  function test_marked_shows_the_dot_in_both_looks() {
    for (const props of [
      {},
      {
        "icon": "star",
        "description": "Text"
      }
    ]) {
      const tile = createTemporaryObject(tileComp, root, props);
      const dots = dotsOf(tile).filter(dot => dot.visible);
      compare(dots.length, 0, "no dot while unmarked");
      tile.marked = true;
      tryVerify(() => dotsOf(tile).some(dot => dot.visible && dot.opacity > 0.99));
      const dot = dotsOf(tile).find(it => it.visible);
      const spot = dot.mapToItem(tile, 0, 0);
      verify(spot.x >= 0 && spot.x + dot.width <= tile.width, "the dot sits inside the tile");
    }
  }

  function test_a_tag_shows_in_either_look() {
    const preview = createTemporaryObject(tileComp, root, {
      "tag": "On screen"
    });
    verify(!preview.card, "a tag alone makes no card");
    const chip = findAll(preview, it => it.objectName === "previewTag")[0];
    verify(chip.visible, "the badge shows");
    compare(chip.text, "On screen");
    const frame = findAll(preview, it => it.objectName === "previewFrame")[0];
    const at = chip.mapToItem(preview, 0, 0);
    const box = frame.mapToItem(preview, 0, 0);
    verify(at.x >= box.x && at.y >= box.y && at.x + chip.width <= box.x + frame.width && at.y + chip.height <= box.y + frame.height, "inside the preview box");
    const card = createTemporaryObject(tileComp, root, {
      "tag": "On screen",
      "icon": "star"
    });
    verify(card.card);
    verify(!findAll(card, it => it.objectName === "previewTag")[0].visible, "no corner badge on a card");
    verify(findAll(card, it => it.text === "On screen" && it.visible && it.objectName !== "previewTag").length > 0, "the tag is by the title");
  }

  function test_dimmed_greys_the_content_and_still_clicks() {
    const tile = createTemporaryObject(tileComp, root, {
      "icon": "star",
      "description": "Text",
      "dimmed": true
    });
    waitForRendering(tile);
    const grey = findAll(tile, it => it.opacity === Style.opacityDisabled && it.visible);
    verify(grey.length > 0, "content is greyed");
    let clicks = 0;
    tile.clicked.connect(() => clicks++);
    mouseClick(tile, tile.width / 2, tile.height / 2);
    compare(clicks, 1);
    tile.dimmed = false;
    compare(findAll(tile, it => it.opacity === Style.opacityDisabled && it.visible).length, 0);
  }

  function test_inset_puts_the_preview_that_far_in() {
    const tile = createTemporaryObject(tileComp, root, {
      "inset": 12
    });
    waitForRendering(tile);
    const slots = findAll(tile, it => it.label === "preview tile");
    compare(slots.length, 1);
    compare(slots[0].mapToItem(tile, 0, 0).x, 12);
    compare(tile.contentHeight, 60 + 24 + Widget.height + tile.captionRoom);
  }

  Component {
    id: probeComp

    StyledText {
      text: "probe"
    }
  }

  // A preview that takes the hover, as a bar widget's click area does
  Component {
    id: hoverComp

    Item {
      enabled: false

      MouseArea {
        objectName: "previewArea"
        anchors.fill: parent
        hoverEnabled: true
      }
    }
  }

  function test_a_preview_fades_in_without_rising() {
    const tile = createTemporaryObject(tileComp, root, {
      "preview": hoverComp
    });
    const slot = findAll(tile, it => it.label === "preview tile")[0];
    let rose = 0;
    slot._enterChanged.connect(() => rose = Math.max(rose, slot._enter));
    tryVerify(() => slot.item !== null, 2000);
    wait(Appearance.animNormal + 50);
    compare(rose, 0, "the preview never slides");
    compare(slot.transform.length, 0, "no slide built");
  }

  function test_hover_over_the_preview_keeps_the_tile_hovered() {
    const tile = createTemporaryObject(tileComp, root, {
      "preview": hoverComp
    });
    waitForRendering(tile);
    const layer = harness.stateLayerOf(tile);
    const area = findAll(tile, it => it.objectName === "previewArea")[0];
    mouseMove(tile, 4, tile.height - Widget.height / 2);
    tryVerify(() => layer.hovered, 1000, "hovered at the rim");
    mouseMove(tile, tile.width / 2, tile.height / 2 - Widget.height / 2);
    tryVerify(() => layer.hovered, 1000, "still hovered over the preview");
    compare(area.containsMouse, false);
    let clicks = 0;
    tile.clicked.connect(() => clicks++);
    mouseClick(tile, tile.width / 2, tile.height / 2 - Widget.height / 2);
    compare(clicks, 1);
    mouseMove(root, root.width - 2, root.height - 2);
    tryVerify(() => !layer.hovered, 1000, "not hovered outside");
    tile.disabledReason = "x";
    mouseMove(tile, tile.width / 2, tile.height / 2 - Widget.height / 2);
    wait(50);
    compare(layer.hovered, false);
    tile.disabledReason = "";
    tile.selected = true;
    compare(layer.visible, false);
  }

  // The tile's hover tooltip: its LazyLoader (a stand-in in the harness that builds nothing) and the tip it would make
  function tipOf(tile) {
    const lazy = tile.data.find(it => it.active !== undefined && it.component !== undefined);
    return {
      "lazy": lazy,
      "make": () => lazy.component.createObject(tile)
    };
  }

  function test_tooltip_text_shows_on_hover_and_a_reason_wins() {
    const tile = createTemporaryObject(tileComp, root, {
      "tooltipText": "About it"
    });
    waitForRendering(tile);
    const tip = tipOf(tile);
    compare(tip.lazy.active, false, "not before the pointer is over it");
    mouseMove(tile, 4, tile.height - Widget.height / 2);
    tryVerify(() => tip.lazy.active, 1000, "a tooltipText shows on hover");
    compare(tip.make().text, "About it");
    tile.disabledReason = "Not here";
    compare(tip.lazy.active, true);
    compare(tip.make().text, "Not here");
    tile.disabledReason = "";
    tile.tooltipText = "";
    compare(tip.lazy.active, false, "no text, no tooltip");
    tile.icon = "star";
    tile.tooltipText = "On a card";
    compare(tip.lazy.active, true, "a card shows its tooltipText too");
    tile.disabledReason = "Card reason";
    compare(tip.lazy.active, false, "a disabled card says its reason in its own line");
  }

  function test_border_shows_only_under_the_pointer() {
    const tile = createTemporaryObject(tileComp, root);
    waitForRendering(tile);
    compare(tile.border.width, 0);
    mouseMove(tile, tile.width / 2, tile.height / 2);
    tryVerify(() => tile.border.width === Style.hairline, 1000, "hairline under the pointer");
    mouseMove(root, root.width - 2, root.height - 2);
    tryVerify(() => tile.border.width === 0, 1000, "none off the tile");
    tile.disabledReason = "x";
    mouseMove(tile, tile.width / 2, tile.height / 2);
    wait(50);
    compare(tile.border.width, 0);
    tile.disabledReason = "";
    tile.selected = true;
    compare(tile.border.width, Style.focusWidth);
  }

  function test_preview_tone_frames_the_preview() {
    const tile = createTemporaryObject(tileComp, root, {
      "inset": 12,
      "previewTone": "page",
      "preview": probeComp
    });
    waitForRendering(tile);
    const frames = findAll(tile, it => it.objectName === "previewFrame" && it.visible);
    compare(frames.length, 1);
    const frame = frames[0];
    verify(Qt.colorEqual(frame.color, Style.fillPage));
    verify(!Qt.colorEqual(frame.color, tile.color));
    verify(!Qt.colorEqual(Style.surfacePage, Style.surface));
    compare(frame.radius, Style.concentric(tile.radius, 12));
    const spot = frame.mapToItem(tile, 0, 0);
    compare(spot.x, 12);
    compare(spot.y, 12);
    compare(frame.width, tile.width - 24);
    compare(frame.height, 60);
    const label = findAll(tile, it => it.text === "Name" && it.visible)[0];
    verify(Math.abs(spot.y + frame.height + Widget.smallPadding - label.mapToItem(tile, 0, 0).y) <= 1);
    const probe = findAll(tile, it => it.text === "probe")[0];
    compare(InkHost.find(probe.parent).inkScope, Style.inkPage);
  }

  function test_untoned_preview_keeps_its_place() {
    const tile = createTemporaryObject(tileComp, root, {
      "preview": probeComp
    });
    waitForRendering(tile);
    compare(findAll(tile, it => it.objectName === "previewFrame" && it.visible).length, 0);
    const slot = findAll(tile, it => it.label === "preview tile")[0];
    tryVerify(() => slot.mapToItem(tile, 0, 0).y === Widget.smallPadding, 1000, "the slot's place once it has risen in");
    const probe = findAll(tile, it => it.text === "probe")[0];
    compare(InkHost.find(probe.parent).inkScope, Style.inkSurface);
    tile.inset = 12;
    const label = findAll(tile, it => it.text === "Name" && it.visible)[0];
    tryVerify(() => slot.mapToItem(tile, 0, 0).y === 12 + Widget.smallPadding / 2, 1000, "the slot's place at inset 12");
    verify(slot.mapToItem(tile, 0, slot.height).y <= label.mapToItem(tile, 0, 0).y);
  }

  function test_outward_draws_an_arrow_on_a_card_only() {
    const card = createTemporaryObject(tileComp, root, {
      "icon": "star",
      "description": "Text"
    });
    const arrows = tile => findAll(tile, it => it.objectName === "outwardIcon" && it.visible);
    compare(arrows(card).length, 0, "false draws none");
    card.outward = true;
    compare(arrows(card).length, 1, "a card draws it");
    compare(arrows(card)[0].text, "arrow_outward");
    const preview = createTemporaryObject(tileComp, root, {
      "outward": true
    });
    verify(!preview.card);
    compare(arrows(preview).length, 0, "the preview look draws none");
  }
}
