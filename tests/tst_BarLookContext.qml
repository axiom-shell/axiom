import QtQuick
import QtTest
import qs.components.methods
import qs.components.methods.bar
import "bar/Fixtures.js" as Fixtures

// BarLookContext's pure rules: the `$bar.<key>` a widget's options' x-showIf
// ask of the look their bar resolves, and the traits they ask for.
TestCase {
  id: root

  name: "BarLookContext"

  // A bar's look from the shared style and `own`, geometry-less (context
  // reads none)
  function look(own) {
    return BarLook.resolve(Fixtures.defaults("BarStyle"), own, null);
  }

  // `$bar.<key>`: every BarStyle key, shape and grouping as drawn (the
  // shape whether boxed or not, as the inspector has it), and the traits
  // the user sees (contextTraits)
  function test_context() {
    const context = BarLookContext.context(root.look({
      "widgetStyle": "split",
      "splitIcon": "badge",
      "widgetShape": "tab",
      "widgetGrouping": "powerline"
    }));
    compare(Object.keys(context).sort(), Object.keys(Fixtures.schema().definitions.BarStyle.properties).concat(Object.keys(BarLookContext.contextTraits)).map(key => "$bar." + key).sort());
    compare(context["$bar.widgetShape"], "rounded");
    compare(context["$bar.widgetGrouping"], "separate");
    compare(context["$bar.shadow"], false, "the shadow, flat");
    const plain = BarLookContext.context(root.look({
      "widgetStyle": "plain",
      "widgetShape": "tab"
    }));
    compare([plain["$bar.widgetShape"], plain["$bar.widgetGrouping"]], ["tab", "separate"]);
  }

  // The traits a widget's options ask of its bar (`$bar.<trait>`), per
  // style: [boxed, mergedLook, underlined, ownColorShows, textColorShows,
  // cellsFilled]
  function test_context_traits() {
    const names = ["boxed", "mergedLook", "underlined", "ownColorShows", "textColorShows", "cellsFilled"];
    compare(Object.keys(BarLookContext.contextTraits).sort(), names.slice().sort());
    const row = (style, own) => {
      const context = BarLookContext.context(root.look(Object.assign({
        "widgetStyle": style
      }, own ?? {})));
      return names.map(name => context["$bar." + name]);
    };
    compare(row("filled"), [true, false, false, true, true, true], "filled");
    compare(row("tinted"), [true, false, false, true, false, false], "tinted");
    compare(row("outline"), [true, false, false, true, false, false], "outline");
    compare(row("split"), [true, false, false, true, true, true], "split");
    compare(row("underline"), [false, false, true, true, false, false], "underline");
    compare(row("accentText"), [false, false, false, true, false, false], "colored icons");
    compare(row("plain"), [false, false, false, false, false, false], "plain text");
    const merged = {
      "widgetGrouping": "merged"
    };
    compare(row("filled", merged), [true, true, false, true, false, true], "a merged filled run: the text reads on the run");
    compare(row("split", merged), [true, true, false, true, true, true], "a merged split run: the icon parts keep theirs");
    compare(row("underline", merged)[1], false, "merged as drawn: an unboxed style draws separate");
    compare(row("tinted", {
      "hoverFill": true
    })[4], true, "filled on hover");
    compare(row("underline", {
      "hoverFill": true
    })[4], false, "no fill on hover where it doesn't apply");
    // A hovered Workspaces cell filled on hover draws its label in the
    // widget's text color (BarWidgetStyle.cell): it shows
    compare(row("tinted", {
      "hoverFill": true
    })[5], true, "cells filled on hover");
    compare(row("outline", {
      "hoverFill": true
    })[5], true, "an outline's cells filled on hover");
    compare(row("underline", {
      "hoverFill": true
    })[5], false, "no cell filled on hover where it doesn't apply");
    compare(row("filled", {
      "widgetTextColor": "base05"
    })[4], false, "the bar's own text color");
  }

  // The Workspaces widget's Text color shows where it draws: in a cell
  // filled in its color, or one filled while hovered (Fill on hover on a
  // tinted or outline bar), and only while the bar's text color is Auto
  function test_workspaces_text_color_shows_where_it_draws() {
    const condition = Fixtures.schema().definitions.WorkspacesWidget.properties.properties.properties.foregroundColor["x-showIf"];
    const shows = (own, options) => {
      const context = BarLookContext.context(root.look(own));
      return SchemaLayout.showIfHolds(condition, key => key.startsWith("$bar.") ? context[key] : (options ?? {
            "cellLabels": "numbers"
          })[key]);
    };
    verify(shows({
      "widgetStyle": "filled"
    }), "filled cells");
    verify(!shows({
      "widgetStyle": "tinted"
    }), "tinted cells: the label reads on the bar");
    verify(shows({
      "widgetStyle": "tinted",
      "hoverFill": true
    }), "a tinted cell filled on hover");
    verify(shows({
      "widgetStyle": "outline",
      "hoverFill": true
    }), "an outline cell filled on hover");
    verify(!shows({
      "widgetStyle": "underline",
      "hoverFill": true
    }), "no fill on hover on an underline");
    verify(!shows({
      "widgetStyle": "tinted",
      "hoverFill": true
    }, {
      "cellLabels": "none"
    }), "no label to color");
    verify(!shows({
      "widgetStyle": "tinted",
      "hoverFill": true,
      "widgetTextColor": "base05"
    }), "the bar's own text color");
  }
}
