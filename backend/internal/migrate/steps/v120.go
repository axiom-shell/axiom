package steps

import (
	"fmt"

	"github.com/axiom-shell/axiom/backend/internal/jsonx"
)

// v120 drops the Bar editor page (bars are edited in Layouts): see retirePage.
func v120(cfg *jsonx.Object) []string {
	return retirePage(cfg, "BarEditor", "Bar editor", "bars", "Layouts", "Layouts")
}

// retirePage drops a page type that another page took over: every `Overlay.items`
// object of type pageType goes (whatever its id), and every stored reference
// to that page opens `to` instead: a bar Button (`properties.action`
// overlayPage, `properties.page`), a keybind, a saved preset's bind and a hot
// corner (`action` overlayPage, `argument`). A Custom page named pageType is
// what those references mean then, so they are left alone. to is the page key
// references get (`Layouts`, or a Settings category's link), toLabel its words
// in the messages; label is the page's name in the messages, edited what it
// took over. Values are matched by shape, never by position.
func retirePage(cfg *jsonx.Object, pageType, label, edited, to, toLabel string) []string {
	var changes []string
	overlay := object(cfg, "Overlay")
	custom := false
	if overlay != nil {
		if items, _ := overlay.Value("items").(*jsonx.Array); items != nil {
			kept := items.Items[:0:0]
			dropped := 0
			for _, item := range items.Items {
				page, _ := item.(*jsonx.Object)
				if page != nil && page.Value("type") == pageType {
					dropped++
					continue
				}
				if page != nil && page.Value("type") == "Custom" && page.Value("name") == pageType {
					custom = true
				}
				kept = append(kept, item)
			}
			if dropped > 0 {
				items.Items = kept
				changes = append(changes, "Overlay.items: removed the "+label+" page; "+edited+" are edited in "+toLabel)
			}
		}
	}
	if custom {
		return changes
	}
	refs := 0
	open := func(o *jsonx.Object, pageKey string) {
		if o != nil && o.Value("action") == "overlayPage" && o.Value(pageKey) == pageType {
			o.Set(pageKey, to)
			refs++
		}
	}
	eachObject := func(list any, fn func(*jsonx.Object)) {
		items, _ := list.(*jsonx.Array)
		if items == nil {
			return
		}
		for _, item := range items.Items {
			o, _ := item.(*jsonx.Object)
			fn(o)
		}
	}
	openArgument := func(o *jsonx.Object) { open(o, "argument") }
	if keybinds := object(cfg, "Keybinds"); keybinds != nil {
		eachObject(keybinds.Value("binds"), openArgument)
		eachObject(keybinds.Value("presets"), func(preset *jsonx.Object) {
			if preset != nil {
				eachObject(preset.Value("binds"), openArgument)
			}
		})
	}
	if corners := object(cfg, "HotCorners"); corners != nil {
		eachObject(corners.Value("items"), openArgument)
	}
	if bars := object(cfg, "Bars"); bars != nil {
		eachObject(bars.Value("items"), func(bar *jsonx.Object) {
			if bar == nil {
				return
			}
			widgets, _ := bar.Value("widgets").(*jsonx.Object)
			if widgets == nil {
				return
			}
			for _, section := range []string{"left", "center", "right"} {
				eachObject(widgets.Value(section), func(widget *jsonx.Object) {
					if widget != nil && widget.Value("type") == "Button" {
						open(object(widget, "properties"), "page")
					}
				})
			}
		})
	}
	if refs > 0 {
		changes = append(changes, fmt.Sprintf("%d reference(s) to the %s page now open %s", refs, label, toLabel))
	}
	return changes
}
