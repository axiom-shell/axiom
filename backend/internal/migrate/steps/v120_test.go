package steps

import "testing"

func TestV120DropsTheBarEditorPage(t *testing.T) {
	t.Parallel()
	runStepCases(t, 120, []stepCase{
		{"the page is dropped, the others kept in order", `{"Overlay":{"items":[{"id":"settings","type":"Settings"},{"id":"barEditor","type":"BarEditor"},{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"settings","type":"Settings"},{"id":"themes","type":"Themes"}]}}`, true},
		{"a customised id is dropped too", `{"Overlay":{"items":[{"id":"bars2","type":"BarEditor"},{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`, true},
		{"no such page", `{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`,
			`{"Overlay":{"items":[{"id":"themes","type":"Themes"}]}}`, false},
		{"a Button, a keybind, a preset bind and a hot corner open Layouts",
			`{"Bars":{"items":[{"id":"top","widgets":{"left":[{"type":"Button","properties":{"action":"overlayPage","page":"BarEditor"}}],"center":[],"right":[{"type":"Button","properties":{"action":"overlayPage","page":"Themes"}}]}}]},` +
				`"Keybinds":{"binds":[{"action":"overlayPage","argument":"BarEditor"}],"presets":[{"name":"p","binds":[{"action":"overlayPage","argument":"BarEditor"}]}]},` +
				`"HotCorners":{"items":[{"action":"overlayPage","argument":"BarEditor"},{"action":"menu","argument":"BarEditor"}]}}`,
			`{"Bars":{"items":[{"id":"top","widgets":{"left":[{"type":"Button","properties":{"action":"overlayPage","page":"Layouts"}}],"center":[],"right":[{"type":"Button","properties":{"action":"overlayPage","page":"Themes"}}]}}]},` +
				`"Keybinds":{"binds":[{"action":"overlayPage","argument":"Layouts"}],"presets":[{"name":"p","binds":[{"action":"overlayPage","argument":"Layouts"}]}]},` +
				`"HotCorners":{"items":[{"action":"overlayPage","argument":"Layouts"},{"action":"menu","argument":"BarEditor"}]}}`, true},
		{"a Custom page named BarEditor keeps the references", `{"Overlay":{"items":[{"id":"x","type":"BarEditor"},{"id":"c","type":"Custom","name":"BarEditor"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"BarEditor"}]}}`,
			`{"Overlay":{"items":[{"id":"c","type":"Custom","name":"BarEditor"}]},"Keybinds":{"binds":[{"action":"overlayPage","argument":"BarEditor"}]}}`, true},
		{"items not a list", `{"Overlay":{"items":3},"Keybinds":{"binds":3},"Bars":{"items":3}}`,
			`{"Overlay":{"items":3},"Keybinds":{"binds":3},"Bars":{"items":3}}`, false},
		{"odd shapes are left", `{"Overlay":{"items":[3,"x"]},"Keybinds":{"binds":[3],"presets":[5]},"HotCorners":{"items":[null]},"Bars":{"items":[{"widgets":{"left":[3,{"type":"Button","properties":5}],"right":"x"}},4,{"widgets":3}]}}`,
			`{"Overlay":{"items":[3,"x"]},"Keybinds":{"binds":[3],"presets":[5]},"HotCorners":{"items":[null]},"Bars":{"items":[{"widgets":{"left":[3,{"type":"Button","properties":5}],"right":"x"}},4,{"widgets":3}]}}`, false},
		{"no sections", `{"Clock":{}}`, `{"Clock":{}}`, false},
	})
}
