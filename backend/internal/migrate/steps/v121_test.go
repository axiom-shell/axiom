package steps

import "testing"

func TestV121MenuPointBecamePlaced(t *testing.T) {
	t.Parallel()
	runStepCases(t, 121, []stepCase{
		{"a point menu is renamed and reset", `{"Menus":{"items":[{"id":"a","freeAnchor":{"at":"point","x":80,"y":30}}]}}`,
			`{"Menus":{"items":[{"id":"a","freeAnchor":{"at":"placed"}}]}}`, true},
		{"a centre menu loses its filled x / y", `{"Menus":{"items":[{"id":"a","freeAnchor":{"at":"centre","x":50,"y":50}}]}}`,
			`{"Menus":{"items":[{"id":"a","freeAnchor":{"at":"centre"}}]}}`, true},
		{"a cursor menu without x / y is left", `{"Menus":{"items":[{"id":"a","freeAnchor":{"at":"cursor"}}]}}`,
			`{"Menus":{"items":[{"id":"a","freeAnchor":{"at":"cursor"}}]}}`, false},
		{"a menu without freeAnchor is left", `{"Menus":{"items":[{"id":"a","placement":"edge"}]}}`,
			`{"Menus":{"items":[{"id":"a","placement":"edge"}]}}`, false},
		{"two menus are matched by id, not position", `{"Menus":{"items":[{"id":"b","freeAnchor":{"at":"centre","x":50,"y":50}},{"id":"a","freeAnchor":{"at":"point","x":10,"y":90}}]}}`,
			`{"Menus":{"items":[{"id":"b","freeAnchor":{"at":"centre"}},{"id":"a","freeAnchor":{"at":"placed"}}]}}`, true},
		{"a menu already placed is left", `{"Menus":{"items":[{"id":"a","freeAnchor":{"at":"placed"}}]}}`,
			`{"Menus":{"items":[{"id":"a","freeAnchor":{"at":"placed"}}]}}`, false},
		{"odd shapes are left", `{"Menus":{"items":[5,{"freeAnchor":"x"},{"freeAnchor":{"at":7}}]}}`,
			`{"Menus":{"items":[5,{"freeAnchor":"x"},{"freeAnchor":{"at":7}}]}}`, false},
		{"items not a list", `{"Menus":{"items":3}}`, `{"Menus":{"items":3}}`, false},
		{"no Menus section", `{"Clock":{}}`, `{"Clock":{}}`, false},
	})
}
