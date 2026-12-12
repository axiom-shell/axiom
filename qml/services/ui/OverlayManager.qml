pragma Singleton
import QtQuick

import qs.config
import qs.components.methods
import qs.services.core
import qs.services.compositor
import qs.services.session
import qs.services.apps

// OverlayManager holds the layouts editor's working copy of Overlay.items
// (the editor is the pinned last page). Edits only affect localViews and
// the editor's canvas; the real overlay pages and config.json are
// untouched until saveChanges(). Mirrors BarManager.
//
// Also keeps the page's own state, since the page is unloaded `keptFor`
// after the overlay closes: whether it's editing a page, an edge menu, a bar or the lock
// screen (`editTarget`; the menus are `menus`' (MenuEditor), the bars
// BarManager's and the lock screen LockManager's), the selected
// page, and each overlay's room (for the canvas's "fits" line). The
// selected page's modules are edited through `layout` (GridEditor, which
// also holds the selected module). The Layouts page's view state is
// `layoutsPage`: its open entry is `editEntryId`.
QtObject {
  id: root

  property ConfigDraft _draft: ConfigDraft {
    id: draft
    path: ["Overlay", "items"]
  }
  readonly property alias localViews: draft.local
  readonly property alias savedViews: draft.saved
  readonly property alias isDirty: draft.isDirty
  property int selectedViewIndex: 0
  // What the layouts editor shows: "page" (selectedViewIndex), "menu"
  // (menus.selectedMenuIndex), "bar" (BarManager.selectedBarIndex), "desktop" (DesktopManager's
  // draft), "lockscreen" (LockManager's) or "greeter" (GreeterManager's).
  // The lock screen only while the built-in locker is in use, the login
  // screen only while it's set up (their rows hide otherwise): back on the
  // pages when they stop being
  readonly property string editTarget: (root._editTarget === "lockscreen" && !root.lockscreenEditable) || (root._editTarget === "greeter" && !root.greeterEditable) ? "page" : root._editTarget
  property string _editTarget: "page"
  // The lock screen's layout shows only with the built-in locker
  readonly property bool lockscreenEditable: LockscreenConfig.mode === "quickshell"
  // The login screen's, only once it's set up
  readonly property bool greeterEditable: GreeterConfig.enabled

  // The menus' working copy (editTarget "menu")
  property MenuEditor menus: MenuEditor {}

  property GridEditor layout: GridEditor {
    host: "overlay"
    sizeScale: root.localViews?.[root.selectedViewIndex]?.layout?.grid?.fine ? 2 : 1
    modulesOf: () => root.selectedView()?.type === "Custom" ? root.selectedView().layout.modules : null
    scopeKey: String(root.selectedViewIndex)
    onEdited: root.applyChanges()
  }

  // Why the draft can't be saved as is (empty = savable)
  readonly property var problems: {
    const out = [];
    (root.localViews ?? []).forEach((view, v) => {
      if (view.type === "Custom")
        out.push(...root.layout.problemsFor(view.layout.modules, OverlayConfig.viewLabel(view, v)));
    });
    return out;
  }

  // The layouts editor's drafts: the pages, the menus, the bars and the
  // desktop's, lock screen's and login screen's layouts. Each has
  // isDirty, problems, ensureLoaded(), saveChanges() and resetChanges();
  // the page's Save and Reset and EditsManager's Save all and Discard all
  // go over them
  readonly property var drafts: [root, root.menus, BarManager, DesktopManager.editor, LockManager.editor, GreeterManager.editor]
  readonly property bool layoutsDirty: root.drafts.some(d => d.isDirty)
  // A draft holding modules is dirty: the bars hold none, so an unsaved bar
  // never blocks a module's own-option save
  readonly property bool _moduleDraftsDirty: root.drafts.some(d => d !== BarManager && d.isDirty)
  // Only the dirty drafts', since only they are saved: a saved layout
  // nobody touched never blocks saving the others
  readonly property var layoutsProblems: [].concat(...root.drafts.filter(d => d.isDirty).map(d => d.problems))

  function loadLayouts() {
    root.drafts.forEach(d => d.ensureLoaded());
  }

  // Each save merges onto the latest config; a rejected one stays dirty
  function saveLayouts() {
    root.drafts.filter(d => d.isDirty).forEach(d => d.saveChanges());
  }

  function resetLayouts() {
    root.drafts.filter(d => d.isDirty).forEach(d => d.resetChanges());
  }

  // Keeps the selected page selected where it still exists, by id (a Discard can drop or move the pages before it); a page the reload dropped (an unsaved new or duplicated one) closes its detail
  function loadConfig() {
    const id = root.localViews?.[root.selectedViewIndex]?.id ?? "";
    draft.load();
    const kept = id === "" ? -1 : (root.localViews ?? []).findIndex(view => view.id === id);
    if (id !== "" && kept < 0)
      root.closeEditedDetail("page");
    root.selectedViewIndex = kept >= 0 ? kept : Math.max(0, Math.min(root.selectedViewIndex, (root.localViews?.length ?? 1) - 1));
    root.layout.clearSelection();
    root.layout.clearHistory();
  }

  // Closes the Layouts detail while it shows an entry of `kind` ("page", "menu", "bar"): one a reload dropped
  function closeEditedDetail(kind) {
    if (root.editTarget === kind && root.layoutsPage.detailShown)
      root.layoutsPage.closeDetail();
  }

  // Loads the draft unless it holds unsaved edits (the page is rebuilt
  // whenever the overlay reopens)
  function ensureLoaded() {
    if (!draft.isDirty)
      loadConfig();
  }

  // Call after mutating localViews in place
  function applyChanges() {
    draft.changed();
  }

  // Whether a page differs from the saved page at the same position
  function viewChanged(index) {
    return JSON.stringify(root.localViews?.[index]) !== JSON.stringify(root.savedViews?.[index]);
  }

  // Saves one option of a module shown in `host` (an OverlaySlot's host) at
  // once, to the module's place in the saved config (its card's
  // `saveProperty`): writes `<module path>.properties.<key>` through
  // SettingsManager.commitValues, finding the module in its host's layout
  // (an overlay page or menu by `host.id`, the desktop layout the screen
  // matches). Nothing is written in a preview, with no module id, while
  // the layouts' modules have unsaved edits (their save would overwrite it), for a
  // host with no layout to write to, or when the module isn't there or
  // saves can't be made: false then.
  function saveModuleProperty(host, moduleId, key, value) {
    if (host?.preview || !moduleId || root._moduleDraftsDirty)
      return false;
    const config = ConfigManager.config;
    let prefix = "";
    let modules = null;
    if (host?.kind === "overlay" || host?.kind === "menu") {
      const section = host.kind === "overlay" ? "Overlay" : "Menus";
      const items = config[section].items;
      const page = items.findIndex(item => item.id === host.id);
      modules = items[page]?.layout?.modules;
      prefix = section + ".items." + page + ".layout.modules.";
    } else if (host?.kind === "desktop") {
      const layout = DesktopConfig.matchFor(host.screen, config.Desktop);
      modules = layout?.modules;
      prefix = "Desktop.items." + config.Desktop.items.indexOf(layout) + ".modules.";
    }
    const index = modules?.findIndex(module => module.id === moduleId) ?? -1;
    return index >= 0 && SettingsManager.commitValues({
      [prefix + index + ".properties." + key]: value
    });
  }

  // -- What the editor shows --

  function editPage(index) {
    root._editTarget = "page";
    root.selectView(index);
  }

  function editMenu(index) {
    root._editTarget = "menu";
    root.menus.selectMenu(index);
  }

  function editBar(index) {
    root._editTarget = "bar";
    BarManager.selectBar(index);
  }

  function editDesktop() {
    root._editTarget = "desktop";
    DesktopManager.editor.ensureLoaded();
  }

  function editLockscreen() {
    root._editTarget = "lockscreen";
    LockManager.editor.ensureLoaded();
  }

  function editGreeter() {
    root._editTarget = "greeter";
    GreeterManager.editor.ensureLoaded();
  }

  // The entry the editor shows, by id: "page:<view id>", "menu:<menu id>",
  // "bar:<bar id>", or "desktop", "lockscreen", "greeter"; "" when the selection names
  // nothing (drafts not loaded, no menus, a lock or login screen no longer
  // editable)
  readonly property string editEntryId: {
    const target = root.editTarget;
    if (target !== root._editTarget)
      return "";
    if (target === "page")
      return root.localViews?.[root.selectedViewIndex] ? "page:" + root.localViews[root.selectedViewIndex].id : "";
    if (target === "menu")
      return root.menus.localMenus?.[root.menus.selectedMenuIndex] ? "menu:" + root.menus.localMenus[root.menus.selectedMenuIndex].id : "";
    if (target === "bar")
      return BarManager.localConfig?.[BarManager.selectedBarIndex] ? "bar:" + BarManager.localConfig[BarManager.selectedBarIndex].id : "";
    return target;
  }

  // Selects an entry by its id (editEntryId's inverse), through the
  // edit verbs; an unknown id selects nothing
  function editEntry(id) {
    const [kind, key] = id.split(/:(.*)/);
    const page = kind === "page" ? (root.localViews?.findIndex(view => view.id === key) ?? -1) : -1;
    const menu = kind === "menu" ? (root.menus.localMenus?.findIndex(item => item.id === key) ?? -1) : -1;
    const bar = kind === "bar" ? (BarManager.localConfig?.findIndex(item => item.id === key) ?? -1) : -1;
    if (page >= 0)
      root.editPage(page);
    else if (menu >= 0)
      root.editMenu(menu);
    else if (bar >= 0)
      root.editBar(bar);
    else if (kind === "desktop")
      root.editDesktop();
    else if (kind === "lockscreen")
      root.editLockscreen();
    else if (kind === "greeter")
      root.editGreeter();
  }

  // The Layouts page's view state (its open entry is the editor's selection)
  readonly property EntryPageState layoutsPage: EntryPageState {
    detailId: root.editEntryId
    selectEntry: id => root.editEntry(id)
    sortBy: "manual"
  }
  // The selection naming nothing closes its detail (a discarded new page, the last menu gone, a lock or login screen no longer editable), loaded or not
  onEditEntryIdChanged: {
    if (root.editEntryId === "" && root.layoutsPage.detailShown)
      root.layoutsPage.closeDetail();
  }

  // Opens the detail of what the editor edits (loading the drafts first),
  // or the home when it edits nothing, on Layouts › Mine
  function openEditedDetail() {
    root.loadLayouts();
    root.layoutsPage.selectHomeTab("layouts/mine");
    if (root.editEntryId !== "")
      root.layoutsPage.openDetail(root.editEntryId, null);
    else
      root.layoutsPage.closeDetail();
  }

  // -- Links to a page (`x-link`'s and `x-links`' `page`) --

  // A page link is a view type ("Themes"), or the layouts editor on what it
  // edits ("Layouts:lockscreen", "Layouts:greeter", "Layouts:desktop",
  // "Layouts:bar", "Layouts:widgets"); a target's `tab` is the leaf it selects.
  // I18n.tr("Lock screen") I18n.tr("Login screen") I18n.tr("Desktop") I18n.tr("Bars") I18n.tr("Custom widgets")
  readonly property var _linkTargets: ({
      "lockscreen": {
        "label": "Lock screen",
        "icon": "lock",
        "tab": "layouts/mine"
      },
      "greeter": {
        "label": "Login screen",
        "icon": "login",
        "tab": "layouts/mine"
      },
      "desktop": {
        "label": "Desktop",
        "icon": "desktop_windows",
        "tab": "layouts/mine"
      },
      "bar": {
        "label": "Bars",
        "icon": "toolbar",
        "tab": "layouts/mine"
      },
      "widgets": {
        "label": "Custom widgets",
        "icon": "widgets",
        "tab": "widgets/mine"
      }
    })

  // What a page link leads to inside its page: one the layouts editor
  // edits ("Layouts:lockscreen"), a bar's own setting in Layouts
  // ("Layouts:bar:<Bar key>", its schema title: Bar settings open on the tab holding it),
  // or one custom widget ("Layouts:widgets:<id>", followed in followPageLink)
  function _linkTarget(link) {
    const parts = link.split(":");
    if (parts[0] === "Layouts" && parts[1] === "bar" && parts[2]) {
      const field = ConfigManager.configSchema?.definitions?.Bar?.properties?.[parts[2]];
      return field ? {
        "label": field.title,
        "icon": "tune"
      } : null;
    }
    if (parts[0] === "Settings") {
      const category = SettingsManager.categories.find(c => c.detail !== "" && c.detail === parts[1]);
      return category ? {
        "label": category.name,
        "icon": category.icon,
        "category": category.name
      } : null;
    }
    return parts[0] === "Layouts" ? root._linkTargets[parts[1] ?? ""] ?? null : null;
  }

  // Whether a page link leads anywhere: the page is in the overlay, and
  // what it edits can be edited
  function pageLinkAvailable(link) {
    const target = link.split(":")[1] ?? "";
    if (link.split(":")[0] === "Layouts") {
      if (target === "lockscreen" && !root.lockscreenEditable)
        return false;
      if (target === "greeter" && !root.greeterEditable)
        return false;
    }
    if (link.includes(":") && link.split(":")[0] === "Settings" && !root._linkTarget(link))
      return false;
    return OverlayConfig.hasPage(link.split(":")[0]);
  }

  // The label of each shown hand-built category's page link, by link
  readonly property var detailLinkLabels: SettingsManager.detailLinks.reduce((labels, link) => {
    labels[link] = root.pageLinkLabel(link);
    return labels;
  }, {})

  function pageLinkLabel(link) {
    const target = root._linkTarget(link);
    const page = OverlayConfig.viewLabel({
      "type": link.split(":")[0]
    }, 0);
    return target ? I18n.tr("{0} in {1}", I18n.tr(target.label), page) : page;
  }

  // What a tool page link's tile says about it ("" for none); read when
  // the home draws, never polled
  function pageLinkSummary(link) {
    const page = link.split(":")[0];
    if (page === "Layouts")
      return I18n.tr("{0} pages · {1} bars", OverlayConfig.views.filter(view => !OverlayConfig.isTool(view.type)).length, BarsConfig.liveBars.length);
    if (page === "Keybinds")
      return I18n.tr("{0} binds", KeybindManager.bindCount);
    if (page === "Themes")
      return ThemeManager.activeThemeLabel;
    return "";
  }

  function pageLinkIcon(link) {
    return root._linkTarget(link)?.icon ?? OverlayConfig.viewIcon(link.split(":")[0]);
  }

  // Follows a page link from the current page (the navigator offers the
  // way back), showing what it edits first
  function followPageLink(link) {
    root._openPageLink(link, true);
  }

  // Opens a page link as a stored reference opens it (a bind, a hot corner,
  // a bar Button): no way back
  function openPageLink(link) {
    root._openPageLink(link, false);
  }

  function _openPageLink(link, follow) {
    const page = link.split(":")[0];
    const target = link.split(":")[1] ?? "";
    const settings = page === "Settings" ? root._linkTarget(link) : null;
    if (settings) {
      SettingsManager.openCategory(settings.category, follow);
      return;
    }
    if (page === "Layouts" && target === "bar") {
      root.loadLayouts();
      BarManager.showBarField(link.split(":")[2] ?? "");
      root.editBar(BarManager.selectedBarIndex);
      root.openEditedDetail();
      if (root.layoutsPage.detailShown)
        root.layoutsPage.openInspector("bar");
    } else if (page === "Layouts" && target === "widgets") {
      root.layoutsPage.selectHomeTab(root._linkTargets.widgets.tab);
      const id = link.split(":")[2] ?? "";
      if (id !== "") {
        CustomWidgetsManager.editor.ensureLoaded();
        CustomWidgetsManager.page.openDetail(id, null);
      }
    } else if (page === "Layouts" && target !== "") {
      root.loadLayouts();
      root.layoutsPage.selectHomeTab(root._linkTargets[target]?.tab ?? "layouts/mine");
      root.layoutsPage.openDetail(target, null);
    }
    if (follow)
      ShellManager.followLink(page);
    else
      ShellManager.openOverlayPage(page);
  }

  // The menus, keeping the one selected before
  function editMenus() {
    root._editTarget = "menu";
  }

  // -- Room on each screen --

  // { screenName: { width, height, screenWidth, screenHeight } }: the room
  // each overlay has for a page (drawn px, before the page is shrunk to fit
  // it) and its screen's size, as its OverlayPanel reports them
  readonly property var areas: root._areas
  property var _areas: ({})

  function reportArea(screenName, width, height, screenWidth, screenHeight) {
    const old = root._areas[screenName];
    if (old && old.width === width && old.height === height && old.screenWidth === screenWidth && old.screenHeight === screenHeight)
      return;
    root._areas = Utils.withEntry(root._areas, screenName, {
      "width": width,
      "height": height,
      "screenWidth": screenWidth,
      "screenHeight": screenHeight
    });
  }

  // A screen's overlay is gone (its screen was unplugged)
  function clearArea(screenName) {
    if (screenName in root._areas)
      root._areas = Utils.withEntry(root._areas, screenName, undefined);
    if (screenName in root._fits)
      root._fits = Utils.withEntry(root._fits, screenName, undefined);
  }

  // { screenName: { pageKey: fit } }: the factor (at most 1) each built
  // tool page is shrunk by on a screen, as OverlayPages reports it from that
  // page's PageBox.fitScale. Reported by OverlayPages for its tool pages,
  // never by PageBox, which page windows and the onboarder share. A Custom
  // page's is worked out from its modules (fitOf)
  readonly property var fits: root._fits
  property var _fits: ({})

  // `fit` undefined: the page isn't built (any more), so it has none
  function reportFit(screenName, pageKey, fit) {
    const onScreen = root._fits[screenName] ?? {};
    if (onScreen[pageKey] === fit)
      return;
    const shown = Utils.withEntry(onScreen, pageKey, fit);
    root._fits = Utils.withEntry(root._fits, screenName, Object.keys(shown).length > 0 ? shown : undefined);
  }

  // How much each screen's overlay shrinks a page: [{ screen, scale,
  // capped, card }], scale 1 where it fits. The page's cards and zoom on
  // that screen (OverlayConfig.layoutFor, from the page's own sizing: its
  // drawn card px as `card`, and whether the height shrank them as
  // `capped`), then for a Custom page the share of its room its modules
  // leave, for a tool page what its overlay reported (reportFit; 1 until
  // it is built)
  function fitOf(view) {
    const bounds = GridPlacement.bounds(view.layout?.modules);
    return Object.keys(root.areas).sort().map(screenName => {
      const area = root.areas[screenName];
      const layout = root._layoutOn(screenName, view);
      return {
        "screen": screenName,
        "scale": view.type === "Custom" ? GridPlacement.fitScale(bounds, area.width / layout.zoom, area.height / layout.zoom, OverlayConfig.pageUnit(view, layout.unit)) : (root.fits[screenName]?.[view.id] ?? 1),
        "capped": layout.capped,
        "card": layout.drawn
      };
    });
  }

  // `view`'s cards and zoom on a screen (OverlayConfig.layoutFor on that
  // screen's overlay room), from its own sizing
  function _layoutOn(screenName, view) {
    const area = root.areas[screenName];
    return OverlayConfig.layoutFor({
      "width": area.screenWidth,
      "height": area.screenHeight
    }, area.width, area.height, view.sizing);
  }

  // Where `view`'s grid really shows, on the primary monitor's overlay: the
  // card and gap px as drawn, and the content zoom ({ unit, gap, zoom }), or
  // null without that overlay
  function pageGridOf(view) {
    if (!(General.primaryMonitor in root.areas))
      return null;
    const layout = root._layoutOn(General.primaryMonitor, view);
    return {
      "unit": OverlayConfig.pageUnit(view, layout.unit) * layout.zoom,
      "gap": GridPlacement.cardSpacing * layout.zoom,
      "zoom": layout.zoom
    };
  }

  // How many page units (fractional) `view` has room for on a screen's
  // overlay, before it is shrunk to fit: { cols, rows }, or null without
  // that overlay
  function pageRoomOf(view, screenName) {
    const area = root.areas[screenName];
    if (!area)
      return null;
    const layout = root._layoutOn(screenName, view);
    const step = GridPlacement.stepOf(OverlayConfig.pageUnit(view, layout.unit));
    return {
      "cols": (area.width / layout.zoom + GridPlacement.cardSpacing) / step,
      "rows": (area.height / layout.zoom + GridPlacement.cardSpacing) / step
    };
  }

  // -- Clipboard --

  // The layouts editor's copied modules (clones) and the sizeScale of the
  // grid they came from (the paste rescales), for the shell's session
  readonly property var copiedModules: root._copiedModules
  readonly property int copiedScale: root._copiedScale
  property var _copiedModules: []
  property int _copiedScale: 1

  function copyModules(modules, scale) {
    root._copiedModules = Utils.clone(modules);
    root._copiedScale = scale;
  }

  // Copies of `modules` (from a grid of `scale`) added to the draft of
  // page or menu `entryId` (an editEntryId's form; a Custom page only),
  // as that grid's own paste makes them (GridEditor.pastedCopies): false
  // when the entry isn't one of those or they don't fit. The editor
  // showing that entry starts its history over, as a reload does: an
  // Undo there would otherwise drop the modules.
  function addModulesTo(entryId, modules, scale) {
    const [kind, key] = entryId.split(/:(.*)/);
    const items = kind === "page" ? root.localViews : kind === "menu" ? root.menus.localMenus : null;
    const index = items?.findIndex(item => item.id === key) ?? -1;
    const item = items?.[index];
    if (!item || (kind === "page" && item.type !== "Custom"))
      return false;
    const into = item.layout.modules;
    const copies = root.layout.pastedCopies(modules, scale, into, null, kind === "page" ? "overlay" : "menu", null, item.layout?.grid?.fine ? 2 : 1);
    if (!copies)
      return false;
    into.push(...copies);
    if (kind === "page") {
      root.applyChanges();
      if (index === root.selectedViewIndex)
        root.layout.clearHistory();
    } else {
      root.menus.applyChanges();
      if (index === root.menus.selectedMenuIndex)
        root.menus.layout.clearHistory();
    }
    return true;
  }

  // -- Pages --

  function selectedView() {
    return root.localViews?.[root.selectedViewIndex] || null;
  }

  function selectView(index) {
    root.selectedViewIndex = index;
    root.layout.clearSelection();
  }

  // A new Custom page, selected (tool pages are always in config: they're
  // hidden, never added or removed)
  function addView() {
    const taken = root.localViews.map(v => v.name);
    let n = 1;
    while (taken.includes(I18n.tr("Page {0}", n)))
      n++;
    const name = I18n.tr("Page {0}", n);
    root.localViews.push(ConfigManager.withDefaults({
      "id": Utils.newId(Utils.slug(name) || "page", root.localViews),
      "type": "Custom",
      "name": name,
      "layout": {
        "modules": []
      }
    }, "OverlayView"));
    root.editPage(root.localViews.length - 1);
    applyChanges();
  }

  // Inserts a copy of a Custom page after it and selects it
  function duplicateView(index) {
    const view = root.localViews?.[index];
    if (view?.type !== "Custom")
      return;
    const copy = Utils.clone(view);
    copy.name = I18n.tr("{0} (copy)", OverlayConfig.viewLabel(view, index));
    copy.id = Utils.newId(view.id, root.localViews);
    root.localViews.splice(index + 1, 0, copy);
    root.editPage(index + 1);
    applyChanges();
  }

  function removeView(index) {
    if (root.localViews?.[index]?.type !== "Custom")
      return;
    // The selected page stays selected unless it's the one removed
    const selectedView = root.selectedView();
    root.localViews.splice(index, 1);
    const kept = root.localViews.indexOf(selectedView);
    if (kept >= 0)
      root.selectedViewIndex = kept;
    else
      root.selectView(Math.max(0, Math.min(root.selectedViewIndex, root.localViews.length - 1)));
    applyChanges();
  }

  // The selected page stays selected wherever it ends up
  function moveView(from, to) {
    const selectedView = root.selectedView();
    if (GridPlacement.moveTo(root.localViews, from, to) < 0)
      return;
    root.selectedViewIndex = Math.max(0, root.localViews.indexOf(selectedView));
    applyChanges();
  }

  // One of a page's own fields (name, icon, sizing, visible), or its double grid
  // ("fineGrid": layout.grid.fine), which rescales the modules' places so
  // they stay put
  function updateViewField(index, key, value) {
    const view = root.localViews?.[index];
    if (!view)
      return;
    if (key === "fineGrid") {
      if (!!view.layout.grid.fine === value)
        return;
      (view.layout.modules ?? []).forEach(module => {
        if (module?.place)
          module.place = GridPlacement.scalePlace(module.place, value);
      });
      view.layout.grid.fine = value;
      // Older snapshots are on the other grid
      if (index === root.selectedViewIndex)
        root.layout.clearHistory();
      applyChanges();
      return;
    }
    if (JSON.stringify(view[key]) === JSON.stringify(value))
      return;
    // A form emits an edit inside the sizing as the whole sizing: keep what
    // the sizing's link means
    if (key === "sizing")
      value = Sizing.edited(view[key], value);
    view[key] = value;
    applyChanges();
  }

  function renameView(index, name) {
    root.updateViewField(index, "name", name);
  }

  // Shown in the navigator (true) or hidden; hidden pages keep their place
  function setViewVisible(index, visible) {
    const view = root.localViews?.[index];
    if (!view || (view.visible !== false) === visible)
      return;
    if (visible)
      delete view.visible;
    else
      view.visible = false;
    applyChanges();
  }

  // -- How a page opens --

  // Whether `view` is saved under its page key: bar buttons and keybinds
  // are saved by other editors, so they may only open a saved page
  function isSaved(view) {
    const key = OverlayConfig.pageKey(view);
    return key !== "" && (root.savedViews ?? []).some(saved => OverlayConfig.pageKey(saved) === key);
  }

  // Adds a Button that opens the selected page to bar `barIndex`'s `zone`,
  // in the bar editor's draft (saved from there or with Save all), then
  // opens the bar editor on that bar
  function addBarButton(barIndex, zone) {
    const view = root.selectedView();
    if (!root.isSaved(view))
      return;
    BarManager.addWidgetTo(barIndex, zone, {
      "type": "Button",
      "properties": {
        "action": "overlayPage",
        "page": OverlayConfig.pageKey(view),
        "icon": OverlayConfig.pageIcon(view),
        "tooltip": OverlayConfig.viewLabel(view, root.selectedViewIndex)
      }
    });
    root.editBar(barIndex);
    root.openEditedDetail();
    ShellManager.openOverlayPage("Layouts");
  }

  // Adds a keybind that opens the selected page, then opens the keybinds
  // page's editor recording its key
  function addKeybind() {
    const view = root.selectedView();
    if (!root.isSaved(view))
      return;
    KeybindManager.editor.addAndRecord({
      "action": "overlayPage",
      "argument": OverlayConfig.pageKey(view)
    });
  }

  // What a bar widget opens that this editor edits (the other way round
  // from addBarButton: a Button's page or menu, or a widget's menu popout):
  // { kind: "page" | "menu", index, label }, or null
  // A Button's click action first, then a menu popout; one that's gone is
  // passed over
  function openedBy(widget) {
    const props = widget?.type === "Button" ? widget.properties ?? {} : {};
    const menus = root.menus.localMenus ?? MenusConfig.menus;
    const menuTarget = id => {
      const index = id ? menus.findIndex(menu => menu.id === id) : -1;
      return index < 0 ? null : {
        "kind": "menu",
        "index": index,
        "label": root.menus.menuLabel(menus[index], index)
      };
    };
    const pageTarget = key => {
      const views = root.localViews ?? OverlayConfig.views;
      const index = key ? views.findIndex(view => OverlayConfig.pageKey(view) === key) : -1;
      return index < 0 ? null : {
        "kind": "page",
        "index": index,
        "label": OverlayConfig.viewLabel(views[index], index)
      };
    };
    const click = props.action === "menu" ? menuTarget(props.menu) : props.action === "overlayPage" ? pageTarget(props.page) : null;
    return click ?? MenusConfig.menusOpenedBy(widget).map(menuTarget).find(target => target !== null) ?? null;
  }

  // Shows what a bar widget opens in this editor
  function editOpenedBy(widget) {
    root.ensureLoaded();
    root.menus.ensureLoaded();
    const target = root.openedBy(widget);
    if (!target)
      return;
    if (target.kind === "menu")
      root.editMenu(target.index);
    else
      root.editPage(target.index);
    root.openEditedDetail();
    ShellManager.followLink("Layouts");
  }

  // A new free menu for the bar editor's widget at `zone`/`index` (on the
  // selected bar), set in its field at `path` (its popout's ["popout",
  // "menu"], or a Button's click ["menu"]), then edited here as
  // editOpenedBy does. The menu is saved at once (the bar draft may only
  // point at a saved menu: MenuEditor.isSaved); the widget's change
  // stays in the bar draft, undoable
  function newMenuFor(zone, index, path) {
    const widget = BarManager.selectedBar()?.widgets?.[zone]?.[index];
    if (!widget || !path?.length)
      return;
    root.ensureLoaded();
    root.menus.ensureLoaded();
    const menu = root.menus.addSavedMenu("popout");
    if (!menu)
      return;
    // A nested field is set as its whole top-level object
    const key = path[0];
    const value = ConfigOps.apply({
      [key]: Utils.clone(widget.properties?.[key] ?? {})
    }, [
      {
        "op": "set",
        "path": path,
        "value": menu.id
      }
    ])[key];
    BarManager.updateWidgetProperty(zone, index, key, value);
    root.editMenu(root.menus.selectedMenuIndex);
    root.openEditedDetail();
    ShellManager.followLink("Layouts");
  }

  // -- Save / reset --

  // Merged onto the latest real config; stays dirty if rejected
  function saveChanges() {
    if (root.problems.length > 0)
      return false;
    return draft.save();
  }

  function resetChanges() {
    loadConfig();
  }
}
