import QtQuick
import QtTest
import qs.components.methods.bar
import "bar/Fixtures.js" as Fixtures

// How long BarEngine's stages take: `solve` over the fixture's chain bars
// (each of three widget sets, every widget's measure at 36 scales), `drawn`
// over the same with 0, 1 and 3 sections and widgets gliding, and `model`
// over the model inputs of bar sets, each stage's mean printed as a `sweep:`
// line beside its budget. The budgets are those of docs/dev/engines.md
// (Reactivity and budgets); a test fails only on a mean over five times the
// budget, so a slow machine stays green: the printed mean is what is read
// against the budget.
TestCase {
  id: root

  name: "BarInvariants"

  SweepBudget {
    id: budget

    testCase: root
  }

  // The chain widgets, the chain edge widgets, and the two joined section by section
  readonly property var widgetSets: {
    const first = Fixtures.chainWidgets();
    const second = Fixtures.chainEdgeWidgets();
    const joined = {};
    for (const section of Object.keys(first))
      joined[section] = first[section].concat(second[section]);
    return [first, second, joined];
  }

  // `widgets` with every widget's preferred and minimum scaled, 36 times
  function scaledWidgets(widgets) {
    const scaled = [];
    for (let k = 0.25; k <= 9; k += 0.25) {
      const out = {};
      for (const section of Object.keys(widgets))
        out[section] = widgets[section].map(widget => Object.assign({}, widget, {
            "preferred": widget.preferred * k,
            "minimum": widget.minimum * k
          }));
      scaled.push(out);
    }
    return scaled;
  }

  function test_solve_time() {
    for (const widgets of root.widgetSets) {
      const inputs = [];
      for (const key of Object.keys(Fixtures.chainLengths()))
        for (const scaled of root.scaledWidgets(widgets))
          inputs.push(Fixtures.solveInput(Fixtures[key.split("/")[0]](), key, scaled));
      const count = Object.keys(widgets).reduce((sum, section) => sum + widgets[section].length, 0);
      budget.check("solve", BarEngine.solve, inputs, ` over ${count} widgets`);
    }
  }

  function test_drawn_time() {
    const glides = [["section:left"], ["section:left", "section:right", "widget:left:0"]];
    const inputs = [];
    for (const widgets of root.widgetSets)
      for (const key of Object.keys(Fixtures.chainLengths()))
        for (const scaled of root.scaledWidgets(widgets))
          for (const keys of [[]].concat(glides)) {
            const input = Fixtures.drawnInput(Fixtures[key.split("/")[0]](), key, scaled);
            for (const glide of keys)
              input.motion.gliding[glide] = {
                "start": -10,
                "length": 100
              };
            inputs.push(input);
          }
    budget.check("drawn", BarEngine.drawn, inputs, "");
  }

  function test_model_time() {
    const names = Object.keys(Fixtures.modelInputs).filter(name => {
      const input = Fixtures.modelInputs[name]();
      return input.request === undefined && input.result === undefined;
    });
    const inputs = [];
    for (let cycle = 0; cycle < Math.ceil(200 / names.length); cycle++)
      for (const name of names)
        inputs.push(Fixtures.modelInputs[name]());
    budget.check("model", BarEngine.model, inputs, "");
  }
}
