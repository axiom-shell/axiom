import QtQuick
import QtTest
import qs.components.methods

TestCase {
  name: "LibraryOrder"

  readonly property var types: [
    {
      "type": "Volume",
      "label": "Volume",
      "group": "Media"
    },
    {
      "type": "Clock",
      "label": "Clock",
      "group": "Time"
    },
    {
      "type": "Mystery",
      "label": "Mystery"
    },
    {
      "type": "Media",
      "label": "Media Player",
      "group": "Media"
    },
    {
      "type": "Agenda",
      "label": "Agenda",
      "group": "Time"
    }
  ]

  function label(type) {
    return type.label;
  }

  function names(list) {
    return list.map(type => type.type);
  }

  function test_sorted_by_label() {
    compare(names(LibraryOrder.sorted(types, label)), ["Agenda", "Clock", "Media", "Mystery", "Volume"]);
  }

  function test_sorted_by_shown_label() {
    // Sorted by what labelOf gives (a translation), not the type
    const shown = {
      "Agenda": "Zeitplan",
      "Clock": "Uhr"
    };
    compare(names(LibraryOrder.sorted(types.filter(t => t.group === "Time"), t => shown[t.type])), ["Clock", "Agenda"]);
  }

  function test_sorted_leaves_input_alone() {
    const input = types.slice();
    LibraryOrder.sorted(input, label);
    compare(names(input), names(types));
  }

  function test_grouped_in_group_order() {
    const sections = LibraryOrder.grouped(types, ["Time", "Empty", "Media"], label);
    compare(sections.map(s => s.name), ["Time", "Media", ""]);
    compare(names(sections[0].types), ["Agenda", "Clock"]);
    compare(names(sections[1].types), ["Media", "Volume"]);
    compare(names(sections[2].types), ["Mystery"]);
  }

  function test_grouped_keep_order_keeps_the_given_order() {
    const given = [
      {
        "type": "b",
        "label": "b",
        "group": "G"
      },
      {
        "type": "a",
        "label": "a",
        "group": "G"
      }
    ];
    compare(names(LibraryOrder.grouped(given, ["G"], label, true)[0].types), ["b", "a"]);
    compare(names(LibraryOrder.grouped(given, ["G"], label)[0].types), ["a", "b"], "by label otherwise");
  }

  function test_grouped_unknown_group_goes_last() {
    const sections = LibraryOrder.grouped(types, ["Time"], label);
    compare(sections.map(s => s.name), ["Time", ""]);
    compare(names(sections[1].types), ["Media", "Mystery", "Volume"]);
  }

  function test_sections_flat() {
    const sections = LibraryOrder.sections(types, ["Time", "Media"], label, false);
    compare(sections.length, 1);
    compare(sections[0].name, "");
    compare(names(sections[0].types), ["Agenda", "Clock", "Media", "Mystery", "Volume"]);
  }

  function test_sections_empty() {
    compare(LibraryOrder.sections([], ["Time"], label, false), []);
    compare(LibraryOrder.sections([], ["Time"], label, true), []);
  }

  function heading(name) {
    return name || "Other";
  }

  function test_filtered_blank_keeps_all() {
    compare(names(LibraryOrder.filtered(types, "", label, heading)), names(types));
    compare(names(LibraryOrder.filtered(types, "  ", label, heading)), names(types));
  }

  function test_filtered_by_label_any_case() {
    compare(names(LibraryOrder.filtered(types, " PLAY", label, heading)), ["Media"]);
  }

  function test_filtered_by_shown_label() {
    compare(names(LibraryOrder.filtered(types, "uhr", t => t.type === "Clock" ? "Uhr" : t.label, heading)), ["Clock"]);
  }

  function test_filtered_by_type() {
    compare(names(LibraryOrder.filtered([
      {
        "type": "SysTray",
        "label": "Tray"
      }
    ], "systray", label, heading)), ["SysTray"]);
  }

  function test_filtered_by_keyword() {
    const typed = [
      {
        "type": "Time",
        "label": "Clock",
        "keywords": ["Time", "Date"]
      },
      {
        "type": "Battery",
        "label": "Battery",
        "keywords": ["Battery Status"]
      },
      {
        "type": "Volume",
        "label": "Volume"
      }
    ];
    compare(names(LibraryOrder.filtered(typed, "date", label, heading)), ["Time"], "a keyword, any case");
    compare(names(LibraryOrder.filtered(typed, "status", label, heading)), ["Battery"], "part of one");
    compare(LibraryOrder.filtered(typed, "speaker", label, heading), [], "none matches");
  }

  function test_filtered_by_group_heading() {
    compare(names(LibraryOrder.filtered(types, "time", label, heading)), ["Clock", "Agenda"]);
    compare(names(LibraryOrder.filtered(types, "other", label, heading)), ["Mystery"]);
  }

  function test_filtered_no_match() {
    compare(LibraryOrder.filtered(types, "nothing", label, heading), []);
    compare(LibraryOrder.sections(LibraryOrder.filtered(types, "nothing", label, heading), ["Time"], label, true), []);
  }

  function test_filtered_then_grouped() {
    const sections = LibraryOrder.sections(LibraryOrder.filtered(types, "media", label, heading), ["Time", "Media"], label, true);
    compare(sections.map(s => s.name), ["Media"]);
    compare(names(sections[0].types), ["Media", "Volume"]);
  }

  function test_ranked() {
    const rank = {
      "Volume": 2,
      "Clock": 5,
      "Mystery": 2,
      "Media": 0,
      "Agenda": 5
    };
    compare(names(LibraryOrder.ranked(types, type => rank[type.type], label)), ["Agenda", "Clock", "Mystery", "Volume", "Media"], "highest rank first, ties by label");
    compare(names(LibraryOrder.ranked(types, () => 0, label)), names(LibraryOrder.sorted(types, label)), "all ranks 0 is sorted");
    compare(LibraryOrder.ranked(null, () => 0, label), []);
  }

  function test_menu_items_one_section() {
    const rows = LibraryOrder.menuItems(LibraryOrder.sections(types, [], label, false), "add:", label, heading);
    compare(rows.map(r => r.id), ["add:Agenda", "add:Clock", "add:Media", "add:Mystery", "add:Volume"]);
    compare(rows[2].text, "Media Player", "labelled by labelOf");
    compare(rows[0].submenu, undefined, "flat rows");
  }

  function test_menu_items_sections() {
    const rows = LibraryOrder.menuItems(LibraryOrder.sections(types, ["Time", "Media"], label, true), "replace:", label, heading);
    compare(rows.map(r => r.id), ["replace:group:Time", "replace:group:Media", "replace:group:"]);
    compare(rows[2].text, "Other", "headed by headingOf");
    compare(rows[0].submenu.map(r => r.id), ["replace:Agenda", "replace:Clock"]);
    compare(rows[1].submenu[1].text, "Volume");
    compare(LibraryOrder.menuItems([], "add:", label, heading), [], "no sections, no rows");
  }
}
