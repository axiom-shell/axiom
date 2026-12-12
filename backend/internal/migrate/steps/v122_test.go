package steps

import (
	"slices"
	"testing"

	"github.com/axiom-shell/axiom/backend/internal/jsonx"
)

func TestV122DropsTheCustomWidgetsPage(t *testing.T) {
	t.Parallel()
	runStepCases(t, 122, []stepCase{
		{"the page is dropped, the others kept in order", `{"Overlay":{"items":[{"id":"settings","type":"Settings"},{"id":"customWidgets","type":"CustomWidgets"},{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"settings","type":"Settings"},{"id":"themes","type":"Themes"}]}}`, true},
		{"a customised id is dropped too", `{"Overlay":{"items":[{"id":"bars2","type":"CustomWidgets"},{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`, true},
		{"its Content size goes with it", `{"Overlay":{"items":[{"id":"customWidgets","type":"CustomWidgets","sizing":{"mode":"tool"}},{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`, true},
		{"no such page", `{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`, false},
		{"a Button, a keybind, a preset bind and a hot corner open Layouts",
			`{"Bars":{"items":[{"id":"top","widgets":{"left":[{"type":"Button","properties":{"action":"overlayPage","page":"CustomWidgets"}}],"center":[],"right":[{"type":"Button","properties":{"action":"overlayPage","page":"Themes"}}]}}]},` +
				`"Keybinds":{"binds":[{"action":"overlayPage","argument":"CustomWidgets"}],"presets":[{"name":"p","binds":[{"action":"overlayPage","argument":"CustomWidgets"}]}]},` +
				`"HotCorners":{"items":[{"action":"overlayPage","argument":"CustomWidgets"},{"action":"menu","argument":"CustomWidgets"}]}}`,
			`{"Bars":{"items":[{"id":"top","widgets":{"left":[{"type":"Button","properties":{"action":"overlayPage","page":"Layouts"}}],"center":[],"right":[{"type":"Button","properties":{"action":"overlayPage","page":"Themes"}}]}}]},` +
				`"Keybinds":{"binds":[{"action":"overlayPage","argument":"Layouts"}],"presets":[{"name":"p","binds":[{"action":"overlayPage","argument":"Layouts"}]}]},` +
				`"HotCorners":{"items":[{"action":"overlayPage","argument":"Layouts"},{"action":"menu","argument":"CustomWidgets"}]}}`, true},
		{"a Custom page named CustomWidgets keeps the references", `{"Overlay":{"items":[{"id":"x","type":"CustomWidgets"},{"id":"c","type":"Custom","name":"CustomWidgets"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"CustomWidgets"}]}}`,
			`{"Overlay":{"items":[{"id":"c","type":"Custom","name":"CustomWidgets"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"CustomWidgets"}]}}`, true},
		{"items not a list", `{"Overlay":{"items":3},"Keybinds":{"binds":3},"Bars":{"items":3}}`,
			`{"Overlay":{"items":3},"Keybinds":{"binds":3},"Bars":{"items":3}}`, false},
		{"odd shapes are left", `{"Overlay":{"items":[3,"x"]},"Keybinds":{"binds":[3],"presets":[5]},"HotCorners":{"items":[null]},"Bars":{"items":[{"widgets":{"left":[3,{"type":"Button","properties":5}],"right":"x"}},4,{"widgets":3}]}}`,
			`{"Overlay":{"items":[3,"x"]},"Keybinds":{"binds":[3],"presets":[5]},"HotCorners":{"items":[null]},"Bars":{"items":[{"widgets":{"left":[3,{"type":"Button","properties":5}],"right":"x"}},4,{"widgets":3}]}}`, false},
		{"no sections", `{"Clock":{}}`, `{"Clock":{}}`, false},
	})
}

func TestV122Messages(t *testing.T) {
	t.Parallel()
	v, err := jsonx.Unmarshal([]byte(`{"Overlay":{"items":[{"id":"c","type":"CustomWidgets"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"CustomWidgets"}]}}`))
	if err != nil {
		t.Fatal(err)
	}
	got := stepAt(t, 122).Run(v.(*jsonx.Object))
	want := []string{
		"Overlay.items: removed the Custom widgets page; custom widgets are edited in Layouts",
		"1 reference(s) to the Custom widgets page now open Layouts",
	}
	if !slices.Equal(got, want) {
		t.Errorf("got %v\nwant %v", got, want)
	}
}
