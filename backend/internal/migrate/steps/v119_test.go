package steps

import "testing"

func TestV119DropsCustomWidgetSamples(t *testing.T) {
	t.Parallel()
	runStepCases(t, 119, []stepCase{
		{"a widget with samples",
			`{"CustomWidgets":{"items":[{"id":"a","samples":{"x":{}}}]}}`,
			`{"CustomWidgets":{"items":[{"id":"a"}]}}`, true},
		{"two widgets, only the key goes",
			`{"CustomWidgets":{"items":[{"id":"a","samples":{},"bar":{"style":"label"}},{"id":"b","samples":{"x":{}},"bar":{"style":"icon"}}]}}`,
			`{"CustomWidgets":{"items":[{"id":"a","bar":{"style":"label"}},{"id":"b","bar":{"style":"icon"}}]}}`, true},
		{"a widget without them",
			`{"CustomWidgets":{"items":[{"id":"a"}]}}`,
			`{"CustomWidgets":{"items":[{"id":"a"}]}}`, false},
		{"no CustomWidgets", `{"Bars":{}}`, `{"Bars":{}}`, false},
		{"items not an array", `{"CustomWidgets":{"items":3}}`, `{"CustomWidgets":{"items":3}}`, false},
		{"an item that isn't an object",
			`{"CustomWidgets":{"items":[7,{"samples":{"x":{}}}]}}`,
			`{"CustomWidgets":{"items":[7,{}]}}`, true},
	})
}
