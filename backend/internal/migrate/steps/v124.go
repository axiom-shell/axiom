package steps

import "github.com/axiom-shell/axiom/backend/internal/jsonx"

// v124 drops the Window rules page (window rules are edited in Settings ›
// Window rules): its `Overlay.items` object goes, and every stored reference
// to it opens Settings at that category (retirePage).
func v124(cfg *jsonx.Object) []string {
	return retirePage(cfg, "WindowRules", "Window rules", "window rules", "Settings:WindowRules", "Settings › Window rules")
}
