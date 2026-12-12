import QtQuick
import QtTest
import qs.config
import qs.components.reusable
import qs.components.views.CustomWidgets
import qs.services.core

// ModulePreviews, the floating Previews card: it stays opaque over a
// translucent surface setting, however the compositor blurs.
TestCase {
  id: root

  name: "ModulePreviews"
  when: windowShown
  visible: true
  width: 1000
  height: 600

  Harness {
    id: harness
  }

  Item {
    id: stage
    width: 1000
    height: 600
  }

  Component {
    id: previewsComp

    ModulePreviews {
      definition: ({})
      card: 40
      designSize: [4, 2]
    }
  }

  function init() {
    failOnWarning(/TypeError/);
  }

  function cleanup() {
    Appearance.compositorBlurs = false;
  }

  function test_the_card_is_opaque_over_a_translucent_surface_setting() {
    harness.configure({});
    const live = JSON.parse(JSON.stringify(ConfigManager.live));
    live.Appearance.surface.opacity = 80;
    ConfigManager.live = live;
    Appearance.compositorBlurs = true;
    const item = createTemporaryObject(previewsComp, stage);
    verify(item);
    const card = harness.findAll(item, it => it.takesInput === true && it.scrolls === false)[0];
    verify(card, "the card is built");
    compare(Appearance.surfaceAlpha, 0.8, "the setting is translucent");
    compare(card.color.a, 1, "the previews card is opaque");
  }

  function test_the_card_uses_the_in_window_radius() {
    const item = createTemporaryObject(previewsComp, stage);
    verify(item);
    const card = harness.findAll(item, it => it.takesInput === true && it.scrolls === false)[0];
    verify(card, "the card is built");
    compare(card.radius, Style.radius);
  }
}
