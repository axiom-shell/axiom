import QtQuick

// The time check of a sweep test: check(stage, call, inputs, tag) runs a
// stage over its inputs and prints the mean beside the stage's budget.
// tst_BarInvariants and tst_PlacementInvariants use it.
QtObject {
  id: root

  // The TestCase (or a stand-in with verify) the check reports to
  property var testCase: null

  // ms per run (`model` per screen); docs/dev/engines.md, Reactivity and budgets
  readonly property var budgets: ({
      "model": 2,
      "solve": 1,
      "drawn": 0.1
    })

  // One untimed call, then the mean of `call` over `inputs`, printed; fails
  // only on a mean over five times the stage's budget
  function check(stage, call, inputs, tag) {
    call(inputs[0]);
    const started = Date.now();
    for (const input of inputs)
      call(input);
    const total = Date.now() - started;
    const mean = total / inputs.length;
    console.info(`sweep: ${inputs.length} ${stage} runs${tag} in ${total} ms (mean ${mean} ms, budget ${root.budgets[stage]} ms)`);
    root.testCase.verify(mean <= 5 * root.budgets[stage], `${stage}${tag}: mean ${mean} ms over five times ${root.budgets[stage]} ms`);
  }
}
