package steps

import (
	"slices"
	"testing"

	"github.com/axiom-shell/axiom/backend/internal/jsonx"
)

func TestV124DropsTheWindowRulesPage(t *testing.T) {
	t.Parallel()
	runStepCases(t, 124, []stepCase{
		{"the page is dropped, the others kept in order", `{"Overlay":{"items":[{"id":"settings","type":"Settings"},{"id":"windowRules","type":"WindowRules"},{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"settings","type":"Settings"},{"id":"themes","type":"Themes"}]}}`, true},
		{"a customised id is dropped too", `{"Overlay":{"items":[{"id":"rules","type":"WindowRules"},{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`, true},
		{"no such page", `{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`, false},
		{"a Button, a keybind, a preset bind and a hot corner open Settings › Window rules",
			`{"Bars":{"items":[{"id":"top","widgets":{"left":[{"type":"Button","properties":{"action":"overlayPage","page":"WindowRules"}}],"center":[],"right":[{"type":"Button","properties":{"action":"overlayPage","page":"Themes"}}]}}]},` +
				`"Keybinds":{"binds":[{"action":"overlayPage","argument":"WindowRules"}],"presets":[{"name":"p","binds":[{"action":"overlayPage","argument":"WindowRules"}]}]},` +
				`"HotCorners":{"items":[{"action":"overlayPage","argument":"WindowRules"},{"action":"menu","argument":"WindowRules"}]}}`,
			`{"Bars":{"items":[{"id":"top","widgets":{"left":[{"type":"Button","properties":{"action":"overlayPage","page":"Settings:WindowRules"}}],"center":[],"right":[{"type":"Button","properties":{"action":"overlayPage","page":"Themes"}}]}}]},` +
				`"Keybinds":{"binds":[{"action":"overlayPage","argument":"Settings:WindowRules"}],"presets":[{"name":"p","binds":[{"action":"overlayPage","argument":"Settings:WindowRules"}]}]},` +
				`"HotCorners":{"items":[{"action":"overlayPage","argument":"Settings:WindowRules"},{"action":"menu","argument":"WindowRules"}]}}`, true},
		{"a Custom page named WindowRules keeps the references", `{"Overlay":{"items":[{"id":"x","type":"WindowRules"},{"id":"c","type":"Custom","name":"WindowRules"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"WindowRules"}]}}`,
			`{"Overlay":{"items":[{"id":"c","type":"Custom","name":"WindowRules"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"WindowRules"}]}}`, true},
		{"items not a list", `{"Overlay":{"items":3},"Keybinds":{"binds":3},"Bars":{"items":3}}`,
			`{"Overlay":{"items":3},"Keybinds":{"binds":3},"Bars":{"items":3}}`, false},
		{"odd shapes are left", `{"Overlay":{"items":[3,"x"]},"Keybinds":{"binds":[3],"presets":[5]},"HotCorners":{"items":[null]},"Bars":{"items":[{"widgets":{"left":[3,{"type":"Button","properties":5}],"right":"x"}},4,{"widgets":3}]}}`,
			`{"Overlay":{"items":[3,"x"]},"Keybinds":{"binds":[3],"presets":[5]},"HotCorners":{"items":[null]},"Bars":{"items":[{"widgets":{"left":[3,{"type":"Button","properties":5}],"right":"x"}},4,{"widgets":3}]}}`, false},
		{"no sections", `{"Clock":{}}`, `{"Clock":{}}`, false},
	})
}

func TestV124Messages(t *testing.T) {
	t.Parallel()
	v, err := jsonx.Unmarshal([]byte(`{"Overlay":{"items":[{"id":"r","type":"WindowRules"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"WindowRules"}]}}`))
	if err != nil {
		t.Fatal(err)
	}
	got := stepAt(t, 124).Run(v.(*jsonx.Object))
	want := []string{
		"Overlay.items: removed the Window rules page; window rules are edited in Settings › Window rules",
		"1 reference(s) to the Window rules page now open Settings › Window rules",
	}
	if !slices.Equal(got, want) {
		t.Errorf("got %v\nwant %v", got, want)
	}
}
