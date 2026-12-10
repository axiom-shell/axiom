pragma Singleton
import QtQuick

// Which host a free or edge menu opens in and shows in, and on which
// screen: whether a drag is kept (keepsDrag), whether a header drag moves
// the box (canDrag), how its claim ranks (ranksPinned), the screen it
// opens on and shows on (openedOn, shownOn), the hosts it has loaded
// (hosts), what MenuManager.open does with a request (openAction), the
// spot a free menu takes (spot) and its anchor's key (anchorKey).
// Pure: the host passes the menu's state.
QtObject {
  id: root

  // Whether a drag's end is kept as the menu's session spot: a free menu
  // opened on its own (a bind, IPC, a pin reopening), never one a widget
  // opened, nor a popped-out edge menu (its drag is for the moment)
  function keepsDrag(p) {
    return !!p.free && !p.poppedOut && !p.fromWidget;
  }

  // The spot its box takes over its anchor (FreeMenuPlace.place's `spot`): { x, y },
  // its top-left in px on its screen, or null (opener or anchor). `params`:
  //   dragged      where it was dragged to since it opened, or null
  //   popOut       the docked box's spot it popped out at
  //                (MenuManager.poppedOut: { screen, x, y }), or null
  //   fromWidget   opened by a bar widget (its popout, a Button)
  //   session      its session spot (MenuManager.positions:
  //                { screen, x, y, anchor }), or null
  //   screen       its screen's name
  //   anchor       its freeAnchor
  //   draggable    its `draggable`
  // A drag wins, then a pop-out. Opened by a widget it goes to the
  // widget. Else its session spot, while it's draggable, on its screen
  // (dropped once that screen is gone or the menu moved) and its anchor
  // is still the one it was dragged from (a changed freeAnchor drops it).
  function spot(params) {
    if (params.dragged)
      return {
        "x": params.dragged.x,
        "y": params.dragged.y
      };
    if (params.popOut && params.popOut.screen === params.screen)
      return {
        "x": params.popOut.x,
        "y": params.popOut.y
      };
    if (params.fromWidget)
      return null;
    const session = params.session ?? null;
    if (!session || !params.draggable || session.screen !== params.screen || session.anchor !== root.anchorKey(params.anchor))
      return null;
    return {
      "x": session.x,
      "y": session.y
    };
  }

  // A freeAnchor as a session spot keeps it (spot's `anchor` check)
  function anchorKey(anchor) {
    return JSON.stringify(anchor ?? null);
  }

  // Whether an open menu's box moves when dragged by its header: a free
  // menu, or a popped-out edge menu, with `draggable` on
  function canDrag(menu, poppedOut) {
    if (!menu?.draggable)
      return false;
    return menu.placement === "free" || (menu.placement === "edge" && !!menu.popOutButton && !!poppedOut);
  }

  // Whether its claim ranks as pinned (lowest, giving way to a popout
  // over it and coming back, as a pinned edge menu's) while not engaged:
  // a free menu pinned, or a popped-out edge menu (held as if pinned)
  function ranksPinned(pinned, poppedOut) {
    return !!pinned || !!poppedOut;
  }

  // The screen a free menu opens on (its name), decided as it opens
  // (surfaces/menu/MenuHosts) and kept while it's open: an open menu
  // never moves to another screen. `p`:
  //   opener       the screen of the bar widget that opened it (its
  //                popout, a Button), or ""
  //   at           its freeAnchor's `at`
  //   cursor       { x, y }: the cursor in global px, or null (unknown)
  //   screens      the connected screens: [{ name, x, y, width, height }]
  //   configured   its `screen` setting's screen
  // Its widget's screen; else, opening at the cursor, the screen under
  // it; else its configured screen (for `centre` and `point`, or the
  // cursor unknown or off every screen)
  function openedOn(p) {
    if (p.opener)
      return p.opener;
    const cursor = p.cursor ?? null;
    if (p.at === "cursor" && cursor) {
      const under = (p.screens ?? []).find(s => cursor.x >= s.x && cursor.x < s.x + s.width && cursor.y >= s.y && cursor.y < s.y + s.height);
      if (under)
        return under.name;
    }
    return p.configured ?? "";
  }

  // The screen whose free host shows the menu (its name), or "" for none
  // yet. `p`:
  //   popOut       a popped-out edge menu's spot ({ screen, x, y }), or
  //                null
  //   opened       openedOn()'s answer as it opened, "" until decided
  //                (closed, or asking where the cursor is)
  //   atWidget     shown at a bar widget by the edge host: the free host
  //                shows nothing (it hides with its own animation)
  //   screens      the connected screens' names
  //   configured   its `screen` setting's screen
  // A popped-out menu stays on the screen it popped out on, a free menu
  // on the one it opened on; either gone (unplugged), its configured one
  function shownOn(p) {
    if (p.atWidget)
      return "";
    const wanted = p.popOut ? p.popOut.screen : (p.opened ?? "");
    if (wanted === "")
      return "";
    return (p.screens ?? []).includes(wanted) ? wanted : (p.configured ?? "");
  }

  // Which hosts a menu has loaded (surfaces/menu/MenuHosts): { edge,
  // strip, free }. Its placement's, but a popped-out edge menu shows in
  // the free host; its edge host stays until the free one has shown
  // (`freeShown`), so the box hands over with no gap. A free menu at a
  // bar widget (`atWidget`) shows in the edge host; its free host is
  // always loaded (its held window keeps its place in map order,
  // LayerSlot) and shows nothing there (`shownOn` is ""). The edge host
  // shows it once the free host has finished closing (`freeShown`) and
  // waits for the widget's place (`openerKnown`). So `freeShown` means:
  // popped out, the free box is drawn; at a widget, the free host hasn't
  // finished closing. An edge menu that can pop out (`canPopOut`) has its
  // free host loaded from the start too, showing nothing until it pops out
  // (`shownOn`), so popping out maps no window: its held window keeps its
  // place in map order (LayerSlot)
  function hosts(placement, poppedOut, freeShown, atWidget, openerKnown, canPopOut) {
    const popped = placement === "edge" && !!poppedOut;
    const free = placement === "free";
    return {
      "edge": (placement === "edge" && (!popped || !freeShown)) || (free && !!atWidget && !!openerKnown && !freeShown),
      "strip": placement === "strip",
      "free": free || popped || !!canPopOut
    };
  }

  // What MenuManager.open does with a request for a menu: "open" (take
  // it from the request), "engage" (it comes forward where it is) or
  // "none" (leave it). `p`:
  //   poppedOut    the menu is popped out (it stays where it is)
  //   free         a free menu
  //   open         already open
  //   held         pinned or held open (MenuManager.isHeld)
  //   claimKind    how the request ranks: "bar" (a widget's popout) or
  //                "menu" (MenuManager.claimKinds)
  //   atWidget     open at a bar widget now (MenuManager.widgetAnchor)
  //   sameAnchor   the request is from that widget
  // A free menu asked for by a widget (hover) goes to it: from its own
  // window or another widget, unless pinned in its own window (it stays
  // there); asked for again by the widget it's at, it comes forward.
  // Asked for any other way while at a widget, it stays there.
  function openAction(p) {
    if (p.poppedOut)
      return "engage";
    if (!p.free || !p.open)
      return "open";
    if (p.claimKind !== "bar")
      return p.atWidget ? "engage" : "open";
    if (p.held && !p.atWidget)
      return "none";
    return p.sameAnchor ? "engage" : "open";
  }
}
