package steps

import "testing"

func TestV123DropsModuleGrow(t *testing.T) {
	t.Parallel()
	runStepCases(t, 123, []stepCase{
		{"a Custom page module",
			`{"Overlay":{"items":[{"id":"p","type":"Custom","layout":{"modules":[{"type":"Notifications","id":"n","properties":{"grow":4,"showHeader":false}}]}}]}}`,
			`{"Overlay":{"items":[{"id":"p","type":"Custom","layout":{"modules":[{"type":"Notifications","id":"n","properties":{"showHeader":false}}]}}]}}`, true},
		{"a menu module with only grow",
			`{"Menus":{"items":[{"id":"m","layout":{"modules":[{"type":"Updates","id":"u","properties":{"grow":2}}]}}]}}`,
			`{"Menus":{"items":[{"id":"m","layout":{"modules":[{"type":"Updates","id":"u"}]}}]}}`, true},
		{"lock screen, greeter and desktop modules",
			`{"Lockscreen":{"layout":{"modules":[{"type":"Agenda","properties":{"grow":1}}]}},"Greeter":{"layout":{"modules":[{"type":"Agenda","properties":{"grow":1}}]}},"Desktop":{"items":[{"id":"d","modules":[{"type":"Agenda","properties":{"grow":1}}]}]}}`,
			`{"Lockscreen":{"layout":{"modules":[{"type":"Agenda"}]}},"Greeter":{"layout":{"modules":[{"type":"Agenda"}]}},"Desktop":{"items":[{"id":"d","modules":[{"type":"Agenda"}]}]}}`, true},
		{"a module without grow",
			`{"Desktop":{"items":[{"modules":[{"type":"Agenda","properties":{"days":3}}]}]}}`,
			`{"Desktop":{"items":[{"modules":[{"type":"Agenda","properties":{"days":3}}]}]}}`, false},
		{"an already empty properties stays",
			`{"Desktop":{"items":[{"modules":[{"type":"Agenda","properties":{}}]}]}}`,
			`{"Desktop":{"items":[{"modules":[{"type":"Agenda","properties":{}}]}]}}`, false},
		{"grow beside other properties, only it goes",
			`{"Desktop":{"items":[{"modules":[{"type":"Agenda","properties":{"days":3,"grow":2,"count":5}}]}]}}`,
			`{"Desktop":{"items":[{"modules":[{"type":"Agenda","properties":{"days":3,"count":5}}]}]}}`, true},
		{"a nested typed item loses its emptied properties",
			`{"Menus":{"items":[{"layout":{"modules":[{"type":"Submenu","properties":{"other":1,"inner":{"type":"Agenda","properties":{"grow":1}}}}]}}]}}`,
			`{"Menus":{"items":[{"layout":{"modules":[{"type":"Submenu","properties":{"other":1,"inner":{"type":"Agenda"}}}]}}]}}`, true},
		{"no hosts", `{"Bars":{}}`, `{"Bars":{}}`, false},
		{"properties not an object",
			`{"Desktop":{"items":[{"modules":[{"type":"Agenda","properties":3}]}]}}`,
			`{"Desktop":{"items":[{"modules":[{"type":"Agenda","properties":3}]}]}}`, false},
		{"an item that isn't an object",
			`{"Desktop":{"items":[{"modules":[7,{"type":"Agenda","properties":{"grow":1}}]}]}}`,
			`{"Desktop":{"items":[{"modules":[7,{"type":"Agenda"}]}]}}`, true},
		{"a grow outside the module hosts",
			`{"Bars":{"items":[{"type":"Clock","properties":{"grow":1}}]}}`,
			`{"Bars":{"items":[{"type":"Clock","properties":{"grow":1}}]}}`, false},
	})
}
