import QtQuick
import QtTest
import qs.components.methods

TestCase {
  name: "SettingsSearch"

  function row(path, title, description) {
    return {
      "kind": "value",
      "path": path,
      "title": title,
      "schema": {
        "description": description
      }
    };
  }

  readonly property var groups: [
    {
      "key": "Clock",
      "title": "Clock",
      "section": "Time",
      "rows": [row(["Clock", "format"], "Format", "How the time reads"), row(["Clock", "seconds"], "Seconds", "")]
    },
    {
      "key": "Bar",
      "title": "Bar",
      "section": "Bar",
      "rows": [
        {
          "kind": "group",
          "path": ["Bar", "shape"],
          "title": "Shape"
        },
        row(["Bar", "height"], "Height", "In pixels")]
    }
  ]

  function tr(text) {
    return text === "Height" ? "Höhe" : text;
  }

  function keys(groups) {
    return groups.map(group => group.key + ":" + group.rows.map(row => row.path.join(".")).join(","));
  }

  function test_title_keeps_every_row() {
    const index = SettingsSearch.index(groups, tr);
    compare(keys(SettingsSearch.filter(index, "time")), ["Clock:Clock.format,Clock.seconds"], "the section matches");
  }

  function test_row_matches() {
    const index = SettingsSearch.index(groups, tr);
    compare(keys(SettingsSearch.filter(index, "reads")), ["Clock:Clock.format"], "by description");
    compare(keys(SettingsSearch.filter(index, "höhe")), ["Bar:Bar.height"], "by translation");
    compare(keys(SettingsSearch.filter(index, "seconds")), ["Clock:Clock.seconds"], "by title or key");
    compare(keys(SettingsSearch.filter(index, "shape")), [], "a nested object's row never matches itself");
  }

  // A row another one draws (the input method switch, inside the
  // layouts row) is found as the row drawing it
  function test_drawn_by() {
    const drawn = row(["Kb", "method", "enabled"], "Type other languages", "");
    drawn.drawnBy = "Kb.sources";
    const index = SettingsSearch.index([
      {
        "key": "Kb",
        "title": "Keyboard",
        "section": "Input",
        "rows": [row(["Kb", "sources"], "Layouts", ""), drawn]
      }
    ], tr);
    compare(keys(SettingsSearch.filter(index, "other languages")), ["Kb:Kb.sources"]);
    compare(keys(SettingsSearch.filter(index, "keyboard")), ["Kb:Kb.sources"], "listed once");
  }

  // Every row under an `x-row` object (the Bar style block) is found,
  // as the object's row
  function test_object_row() {
    const groups = SchemaLayout.groups({
      "properties": {
        "S": {
          "type": "object",
          "title": "S",
          "properties": {
            "style": {
              "type": "object",
              "title": "Style",
              "x-row": "Block",
              "properties": {
                "width": {
                  "type": "integer",
                  "title": "Outline width"
                },
                "shadow": {
                  "type": "object",
                  "title": "Shadow",
                  "properties": {
                    "size": {
                      "type": "integer",
                      "title": "Shadow size"
                    }
                  }
                }
              }
            }
          }
        }
      }
    }, "S");
    const index = SettingsSearch.index(groups, tr);
    compare(keys(SettingsSearch.filter(index, "outline width")), ["S.style:S.style"]);
    compare(keys(SettingsSearch.filter(index, "shadow size")), ["S.style:S.style"], "inside a nested object");
    compare(keys(SettingsSearch.filter(index, "style")), ["S.style:S.style"], "the card's title: its row once");
  }

  function test_listed_section() {
    compare(SettingsSearch.listedSection({
      "section": "Clock",
      "title": "Clock"
    }), "");
    compare(SettingsSearch.listedSection({
      "section": "Bar",
      "title": "Clock"
    }), "Bar");
  }

  function test_empty() {
    const index = SettingsSearch.index(groups, tr);
    compare(SettingsSearch.filter(index, "zzz"), []);
    compare(SettingsSearch.filter(SettingsSearch.index([], tr), "a"), []);
  }

  function test_keeps_group_fields() {
    const found = SettingsSearch.filter(SettingsSearch.index(groups, tr), "format");
    compare(found[0].title, "Clock");
    compare(groups[0].rows.length, 2, "the input isn't changed");
  }
}
