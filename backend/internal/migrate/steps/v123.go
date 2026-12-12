package steps

import "github.com/axiom-shell/axiom/backend/internal/jsonx"

// v123 drops the Monitors page (monitors are arranged in Settings › Monitors):
// its `Overlay.items` object goes, and every stored reference to it opens
// Settings at that category (retirePage).
func v123(cfg *jsonx.Object) []string {
	return retirePage(cfg, "Monitors", "Monitors", "monitor layouts", "Settings:Monitors", "Settings › Monitors")
}
