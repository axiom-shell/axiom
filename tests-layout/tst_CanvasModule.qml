import QtQuick
import QtTest
import qs.config
import qs.services.ui
import qs.components.views.Layouts

// CanvasModule: the settings button on the primary selection only, over the
// tile's content and clear of the resize zones.
TestCase {
  id: root

  name: "CanvasModule"
  when: windowShown
  visible: true
  width: 400
  height: 300

  Harness {
    id: harness
  }

  // A tile in a stand-in drag layer (an Item: a zone's press maps into it)
  Component {
    id: layerComp

    Item {
      id: layer

      property int selected: 0
      property var group: []
      property bool showSettings: true
      property var dragging: null
      property real tileWidth: 200
      property real tileHeight: 120
      property real slotX: 0
      property real slotY: 0
      property Component tileContent: null
      property alias tile: tile
      property alias editor: editor
      property var resizePlan: null
      function keepShown(plan) {
      }
      readonly property var landingPlace: layer.resizePlan?.place ?? null
      readonly property string draggingKind: layer.dragging?.kind ?? ""
      property var sizeLabel: (w, h) => w + "x" + h
      property var countLabel: n => String(n)

      width: 400
      height: 300

      function moduleIcon(type) {
        return "widgets";
      }
      function moduleLabel(type) {
        return type;
      }

      GridEditor {
        id: editor

        selected: layer.selected
        group: layer.group
      }

      Item {
        x: layer.slotX
        y: layer.slotY

        CanvasModule {
          id: tile

          dragLayer: layer
          index: 0
          step: 40
          gap: 4
          width: layer.tileWidth
          height: layer.tileHeight
          x: 100
          y: 20
          showSettings: layer.showSettings
          tileContent: layer.tileContent
          module: ({
              "type": "clock",
              "properties": {},
              "place": {
                "x": 0,
                "y": 0,
                "w": 1,
                "h": 1
              }
            })
        }
      }
    }
  }

  // Covers the tile and the row above it, where an element's name chip sits
  Component {
    id: coverComp

    Item {
      property var module: null
      property alias presses: cover.presses

      MouseArea {
        id: cover

        property int presses: 0

        y: -60
        width: parent.width
        height: parent.height + 60
        onPressed: presses++
      }
    }
  }

  SignalSpy {
    id: settingsSpy

    signalName: "settingsRequested"
  }

  function initTestCase() {
    harness.configure({});
  }

  function button(layer) {
    return harness.findAll(layer.tile, it => it.iconText === "settings")[0] ?? null;
  }

  function test_press_on_the_button_asks_for_settings_and_starts_no_resize() {
    const layer = createTemporaryObject(layerComp, root);
    const settings = root.button(layer);
    verify(settings !== null);
    settingsSpy.clear();
    settingsSpy.target = layer.tile;
    mouseClick(settings);
    compare(settingsSpy.count, 1);
    compare(layer.resizePlan, null);
    compare(layer.tile.resizing, "");
  }

  function test_press_at_the_top_right_corner_still_resizes() {
    const layer = createTemporaryObject(layerComp, root);
    settingsSpy.clear();
    settingsSpy.target = layer.tile;
    mousePress(layer.tile, layer.tile.width - 2, 2);
    compare(layer.tile.resizing, "ne");
    mouseRelease(layer.tile, layer.tile.width - 2, 2);
    compare(layer.tile.resizing, "");
    compare(settingsSpy.count, 0);
  }

  function test_no_button_unless_shown_on_the_primary_selection_at_rest() {
    let layer = createTemporaryObject(layerComp, root, {
      "showSettings": false
    });
    compare(root.button(layer), null);
    layer = createTemporaryObject(layerComp, root, {
      "selected": -1,
      "group": [0, 1]
    });
    compare(root.button(layer), null);
    layer = createTemporaryObject(layerComp, root, {
      "dragging": {}
    });
    compare(root.button(layer), null);
  }

  function test_small_tile_has_the_button_above_it_where_there_is_room() {
    const layer = createTemporaryObject(layerComp, root, {
      "tileWidth": 60,
      "tileHeight": 40,
      "slotY": 60
    });
    verify(layer.tile.small);
    const settings = root.button(layer);
    verify(settings !== null);
    verify(settings.mapToItem(layer.tile, 0, settings.height).y <= 0);
  }

  function test_button_is_over_the_tile_content_where_they_meet() {
    const layer = createTemporaryObject(layerComp, root, {
      "tileWidth": 60,
      "tileHeight": 40,
      "slotY": 60,
      "tileContent": coverComp
    });
    const cover = harness.findAll(layer.tile, it => it.presses !== undefined && it.module !== undefined && it !== layer.tile)[0];
    verify(cover !== undefined);
    settingsSpy.clear();
    settingsSpy.target = layer.tile;
    mouseClick(root.button(layer));
    compare(settingsSpy.count, 1);
    compare(cover.presses, 0);
  }

  function test_button_stays_inside_the_canvas_at_its_left() {
    const layer = createTemporaryObject(layerComp, root, {
      "tileWidth": 20,
      "tileHeight": 40,
      "slotX": 0,
      "slotY": 60
    });
    const settings = root.button(layer);
    verify(settings !== null);
    verify(settings.mapToItem(layer.tile, 0, 0).x >= -layer.slotX);
  }

  function cleanup() {
    harness.configure({});
  }

  function test_button_covers_no_resize_zone() {
    const cases = [
      {},
      {
        "tileWidth": 60,
        "tileHeight": 40,
        "slotY": 60
      },
      {
        "tileWidth": 200,
        "tileHeight": 40,
        "slotY": 60,
        "fontSize": 10
      }
    ];
    for (const c of cases) {
      harness.configure(c.fontSize ? {
        "fontSize": c.fontSize
      } : {});
      const layer = createTemporaryObject(layerComp, root, {
        "tileWidth": c.tileWidth ?? 200,
        "tileHeight": c.tileHeight ?? 120,
        "slotY": c.slotY ?? 0
      });
      const settings = root.button(layer);
      verify(settings !== null);
      const at = settings.mapToItem(layer.tile, 0, 0);
      const zones = harness.findAll(layer.tile, it => it.corner !== undefined);
      verify(zones.length > 0);
      for (const zone of zones)
        verify(at.x >= zone.x + zone.width || at.x + settings.width <= zone.x || at.y >= zone.y + zone.height || at.y + settings.height <= zone.y, "button covers zone " + zone.modelData);
      if (c.fontSize) {
        verify(!layer.tile.small);
        verify(at.y + settings.height <= 0);
      }
    }
  }
}
