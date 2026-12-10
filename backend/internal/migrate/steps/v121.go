package steps

import (
	"fmt"

	"github.com/axiom-shell/axiom/backend/internal/jsonx"
)

// v121: a free menu's Opens at Point became Placed, and its x / y went from
// percent of the screen to grid cells from centred. Every `Menus.items`
// object whose `freeAnchor` is an object: `at` "point" becomes "placed", and
// `x` and `y` are deleted whatever `at` is (they meant % of the screen;
// defaults fill 0, 0 after the step, so a point menu opens centred until it
// is placed again in the layouts editor). Values are matched by shape,
// never by position.
func v121(cfg *jsonx.Object) []string {
	menus := object(cfg, "Menus")
	if menus == nil {
		return nil
	}
	items, _ := menus.Value("items").(*jsonx.Array)
	if items == nil {
		return nil
	}
	placed, dropped := 0, 0
	for _, item := range items.Items {
		menu, _ := item.(*jsonx.Object)
		if menu == nil {
			continue
		}
		anchor := object(menu, "freeAnchor")
		if anchor == nil {
			continue
		}
		point := anchor.Value("at") == "point"
		if point {
			anchor.Set("at", "placed")
			placed++
		}
		hadX, hadY := anchor.Delete("x"), anchor.Delete("y")
		if !point && (hadX || hadY) {
			dropped++
		}
	}
	var changes []string
	if placed > 0 {
		changes = append(changes, fmt.Sprintf("%d menu(s): Opens at Point became Placed; its spot was reset to centred, place it again in the layouts editor", placed))
	}
	if dropped > 0 {
		changes = append(changes, fmt.Sprintf("%d menu(s): freeAnchor x/y (%% of the screen) removed", dropped))
	}
	return changes
}
