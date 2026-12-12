package steps

import "github.com/axiom-shell/axiom/backend/internal/jsonx"

// v122 drops the Custom widgets page (custom widgets are edited in Layouts ›
// Widgets): its `Overlay.items` object goes, its Content size with it, and
// every stored reference to it opens Layouts (retirePage).
func v122(cfg *jsonx.Object) []string {
	return retirePage(cfg, "CustomWidgets", "Custom widgets", "custom widgets", "Layouts", "Layouts")
}
