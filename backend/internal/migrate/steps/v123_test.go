package steps

import (
	"slices"
	"testing"

	"github.com/axiom-shell/axiom/backend/internal/jsonx"
)

func TestV123DropsTheMonitorsPage(t *testing.T) {
	t.Parallel()
	runStepCases(t, 123, []stepCase{
		{"the page is dropped, the others kept in order", `{"Overlay":{"items":[{"id":"settings","type":"Settings"},{"id":"monitors","type":"Monitors"},{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"settings","type":"Settings"},{"id":"themes","type":"Themes"}]}}`, true},
		{"a customised id is dropped too", `{"Overlay":{"items":[{"id":"screens","type":"Monitors"},{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`, true},
		{"no such page", `{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`, false},
		{"a Button, a keybind, a preset bind and a hot corner open Settings › Monitors",
			`{"Bars":{"items":[{"id":"top","widgets":{"left":[{"type":"Button","properties":{"action":"overlayPage","page":"Monitors"}}],"center":[],"right":[{"type":"Button","properties":{"action":"overlayPage","page":"Themes"}}]}}]},` +
				`"Keybinds":{"binds":[{"action":"overlayPage","argument":"Monitors"}],"presets":[{"name":"p","binds":[{"action":"overlayPage","argument":"Monitors"}]}]},` +
				`"HotCorners":{"items":[{"action":"overlayPage","argument":"Monitors"},{"action":"menu","argument":"Monitors"}]}}`,
			`{"Bars":{"items":[{"id":"top","widgets":{"left":[{"type":"Button","properties":{"action":"overlayPage","page":"Settings:Monitors"}}],"center":[],"right":[{"type":"Button","properties":{"action":"overlayPage","page":"Themes"}}]}}]},` +
				`"Keybinds":{"binds":[{"action":"overlayPage","argument":"Settings:Monitors"}],"presets":[{"name":"p","binds":[{"action":"overlayPage","argument":"Settings:Monitors"}]}]},` +
				`"HotCorners":{"items":[{"action":"overlayPage","argument":"Settings:Monitors"},{"action":"menu","argument":"Monitors"}]}}`, true},
		{"a Custom page named Monitors keeps the references", `{"Overlay":{"items":[{"id":"x","type":"Monitors"},{"id":"c","type":"Custom","name":"Monitors"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"Monitors"}]}}`,
			`{"Overlay":{"items":[{"id":"c","type":"Custom","name":"Monitors"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"Monitors"}]}}`, true},
		{"items not a list", `{"Overlay":{"items":3},"Keybinds":{"binds":3},"Bars":{"items":3}}`,
			`{"Overlay":{"items":3},"Keybinds":{"binds":3},"Bars":{"items":3}}`, false},
		{"odd shapes are left", `{"Overlay":{"items":[3,"x"]},"Keybinds":{"binds":[3],"presets":[5]},"HotCorners":{"items":[null]},"Bars":{"items":[{"widgets":{"left":[3,{"type":"Button","properties":5}],"right":"x"}},4,{"widgets":3}]}}`,
			`{"Overlay":{"items":[3,"x"]},"Keybinds":{"binds":[3],"presets":[5]},"HotCorners":{"items":[null]},"Bars":{"items":[{"widgets":{"left":[3,{"type":"Button","properties":5}],"right":"x"}},4,{"widgets":3}]}}`, false},
		{"no sections", `{"Clock":{}}`, `{"Clock":{}}`, false},
	})
}

func TestV123Messages(t *testing.T) {
	t.Parallel()
	v, err := jsonx.Unmarshal([]byte(`{"Overlay":{"items":[{"id":"m","type":"Monitors"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"Monitors"}]}}`))
	if err != nil {
		t.Fatal(err)
	}
	got := stepAt(t, 123).Run(v.(*jsonx.Object))
	want := []string{
		"Overlay.items: removed the Monitors page; monitor layouts are edited in Settings › Monitors",
		"1 reference(s) to the Monitors page now open Settings › Monitors",
	}
	if !slices.Equal(got, want) {
		t.Errorf("got %v\nwant %v", got, want)
	}
}
