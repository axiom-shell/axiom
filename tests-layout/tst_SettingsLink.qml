import QtQuick
import QtQuick.Layouts
import QtTest
import qs.config
import qs.services.ui
import qs.components.forms

// SettingsLink: in less room than its label needs, the label elides; a page
// link ends in an outward arrow, a setting or run link in a forward one.
// FieldLinks: a link's `{value}` is the field's value.
TestCase {
  id: root

  name: "SettingsLink"
  when: windowShown
  visible: true
  width: 500
  height: 300

  Harness {
    id: harness
  }

  Component {
    id: linkComp

    SettingsLink {
      width: 60
      text: "A very long link label that cannot fit"
      run: () => {}
    }
  }

  Component {
    id: pageLinkComp

    SettingsLink {
      page: "Themes"
    }
  }

  Component {
    id: settingLinkComp

    SettingsLink {
      setting: "A.b"
    }
  }

  Component {
    id: fieldLinksComp

    FieldLinks {
      links: ({
          "page": "Layouts:widgets:{value}"
        })
    }
  }

  function initTestCase() {
    harness.configure({});
  }

  function labelOf(item) {
    if (item.paintedWidth !== undefined && item.text === "A very long link label that cannot fit")
      return item;
    for (const child of item.children) {
      const found = labelOf(child);
      if (found)
        return found;
    }
    return null;
  }

  function test_long_label_elides() {
    const link = createTemporaryObject(linkComp, root);
    verify(link);
    waitForRendering(link);
    const label = root.labelOf(link);
    verify(label);
    verify(label.truncated, "elided in 60 px: label " + label.width);
    verify(label.width < 60, "within the link's width");
  }

  function arrowOf(link) {
    const icons = [];
    const walk = item => {
      if (item.text === "arrow_outward" || item.text === "arrow_forward")
        icons.push(item.text);
      item.children.forEach(walk);
    };
    walk(link);
    return icons;
  }

  function test_a_page_link_ends_in_an_outward_arrow_and_a_run_link_in_a_forward_one() {
    OverlayManager.availableLinks = ["Themes"];
    const page = createTemporaryObject(pageLinkComp, root);
    compare(root.arrowOf(page), ["arrow_outward"]);
    const run = createTemporaryObject(linkComp, root);
    compare(root.arrowOf(run), ["arrow_forward"]);
    SettingsManager.located = {
      "A.b": {
        "title": "B",
        "category": "A"
      }
    };
    const setting = createTemporaryObject(settingLinkComp, root);
    compare(root.arrowOf(setting), ["arrow_forward"]);
  }

  function test_field_links_fill_value() {
    const links = createTemporaryObject(fieldLinksComp, root, {
      "value": "clock"
    });
    verify(links);
    compare(links._expand("Layouts:widgets:{value}"), "Layouts:widgets:clock");
    links.value = "a$&b";
    compare(links._expand("Layouts:widgets:{value}"), "Layouts:widgets:a$&b");
    links.value = "";
    compare(links._expand("Layouts:widgets:{value}"), "Layouts:widgets");
    compare(links._expand("Layouts:greeter"), "Layouts:greeter");
  }
}
