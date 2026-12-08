import QtQuick
import QtTest
import qs.components.methods.menu

// Which host a menu opens in and shows in (MenuHosting)
TestCase {
  name: "MenuHosting"

  function test_keeps_drag() {
    verify(MenuHosting.keepsDrag({
      "free": true,
      "poppedOut": false,
      "fromWidget": false
    }), "a free menu opened on its own");
    verify(!MenuHosting.keepsDrag({
      "free": true,
      "poppedOut": false,
      "fromWidget": true
    }), "a widget's copy");
    verify(!MenuHosting.keepsDrag({
      "free": false,
      "poppedOut": true,
      "fromWidget": false
    }), "a popped-out edge menu");
  }

  function test_can_drag() {
    verify(MenuHosting.canDrag({
      "placement": "free",
      "draggable": true
    }, false));
    verify(!MenuHosting.canDrag({
      "placement": "free",
      "draggable": false
    }, false));
    verify(!MenuHosting.canDrag({
      "placement": "edge",
      "draggable": true,
      "popOutButton": true
    }, false), "docked");
    verify(MenuHosting.canDrag({
      "placement": "edge",
      "draggable": true,
      "popOutButton": true
    }, true), "popped out");
    verify(!MenuHosting.canDrag({
      "placement": "strip",
      "draggable": true,
      "popOutButton": true
    }, true), "never a strip");
  }

  function test_ranks_pinned() {
    verify(MenuHosting.ranksPinned(true, false), "pinned");
    verify(MenuHosting.ranksPinned(false, true), "popped out ranks as a pinned menu");
    verify(!MenuHosting.ranksPinned(false, false), "else as its opener's kind");
  }

  function test_hosts() {
    compare(MenuHosting.hosts("edge", false, false), {
      "edge": true,
      "strip": false,
      "free": false
    });
    compare(MenuHosting.hosts("edge", true, false), {
      "edge": true,
      "strip": false,
      "free": true
    }, "popping out: both, until the free host shows");
    compare(MenuHosting.hosts("edge", true, true), {
      "edge": false,
      "strip": false,
      "free": true
    }, "popped out: the free host alone");
    compare(MenuHosting.hosts("strip", true, true), {
      "edge": false,
      "strip": true,
      "free": false
    }, "a strip never pops out");
    compare(MenuHosting.hosts("free", false, false), {
      "edge": false,
      "strip": false,
      "free": true
    });
    compare(MenuHosting.hosts("free", false, false, true, true), {
      "edge": true,
      "strip": false,
      "free": true
    }, "free at a widget: the edge host shows it, the free host stays loaded (its held window keeps its place)");
    compare(MenuHosting.hosts("free", false, false, true, false), {
      "edge": false,
      "strip": false,
      "free": true
    }, "free at a widget whose place is not taken yet: the free host alone, showing nothing");
    compare(MenuHosting.hosts("free", false, true, true, true), {
      "edge": false,
      "strip": false,
      "free": true
    }, "free at a widget, its own window still shown: the free host until its box has gone");
    compare(MenuHosting.hosts("edge", false, false, false, false, true), {
      "edge": true,
      "strip": false,
      "free": true
    }, "an edge menu that can pop out: its free host is loaded from the start, so popping out maps no window");
    compare(MenuHosting.hosts("edge", true, true, false, false, true), {
      "edge": false,
      "strip": false,
      "free": true
    }, "popped out, docking keeps the free host loaded");
    compare(MenuHosting.hosts("edge", false, false, true), {
      "edge": true,
      "strip": false,
      "free": false
    }, "an edge menu is unaffected by atWidget");
    compare(MenuHosting.hosts("strip", false, false, true), {
      "edge": false,
      "strip": true,
      "free": false
    }, "a strip is unaffected by atWidget");
  }

  function test_open_action() {
    const base = {
      "poppedOut": false,
      "free": true,
      "open": true,
      "held": false,
      "claimKind": "bar",
      "atWidget": false,
      "sameAnchor": false
    };
    const act = over => MenuHosting.openAction(Object.assign({}, base, over));
    compare(act({
      "free": false
    }), "open", "an edge menu: as it was");
    compare(act({
      "poppedOut": true,
      "free": false
    }), "engage", "popped out: stays, brought forward");
    compare(act({
      "open": false
    }), "open", "closed");
    compare(act({}), "open", "open in its own window, a widget asks: handover");
    compare(act({
      "held": true
    }), "none", "pinned in its own window: left there");
    compare(act({
      "atWidget": true,
      "sameAnchor": true
    }), "engage", "at that widget, it asks again");
    compare(act({
      "atWidget": true
    }), "open", "at another widget: moves");
    compare(act({
      "held": true,
      "atWidget": true
    }), "open", "pinned at a widget, another asks: moves");
    compare(act({
      "held": true,
      "atWidget": true,
      "sameAnchor": true
    }), "engage", "pinned at a widget, it asks again");
    compare(act({
      "claimKind": "menu",
      "atWidget": true
    }), "engage", "at a widget, opened another way: stays");
    compare(act({
      "claimKind": "menu"
    }), "open", "in its own window, opened another way");
  }

  // Two screens side by side: DP-1 at 0,0 and HDMI-A-1 to its right
  function screens() {
    return [
      {
        "name": "DP-1",
        "x": 0,
        "y": 0,
        "width": 1000,
        "height": 600
      },
      {
        "name": "HDMI-A-1",
        "x": 1000,
        "y": 0,
        "width": 800,
        "height": 600
      }
    ];
  }

  function test_opened_on() {
    const base = {
      "opener": "",
      "at": "centre",
      "cursor": {
        "x": 1200,
        "y": 300
      },
      "screens": screens(),
      "configured": "DP-1"
    };
    compare(MenuHosting.openedOn(Object.assign({}, base, {
      "opener": "HDMI-A-1"
    })), "HDMI-A-1", "opened by a widget: the widget's screen");
    compare(MenuHosting.openedOn(Object.assign({}, base, {
      "opener": "HDMI-A-1",
      "at": "point"
    })), "HDMI-A-1", "a widget wins over the anchor's screen");
    compare(MenuHosting.openedOn(base), "DP-1", "centre: its configured screen, wherever the cursor is");
    compare(MenuHosting.openedOn(Object.assign({}, base, {
      "at": "point"
    })), "DP-1", "point: its configured screen");
    compare(MenuHosting.openedOn(Object.assign({}, base, {
      "at": "cursor"
    })), "HDMI-A-1", "cursor: the screen under it");
    compare(MenuHosting.openedOn(Object.assign({}, base, {
      "at": "cursor",
      "cursor": null
    })), "DP-1", "the cursor unknown: its configured screen");
    compare(MenuHosting.openedOn(Object.assign({}, base, {
      "at": "cursor",
      "cursor": {
        "x": 1800,
        "y": 300
      }
    })), "DP-1", "off every screen (right edges are outside): its configured screen");
  }

  function test_shown_on() {
    const names = ["DP-1", "HDMI-A-1"];
    compare(MenuHosting.shownOn({
      "popOut": null,
      "opened": "",
      "screens": names,
      "configured": "DP-1"
    }), "", "not decided: no screen yet");
    compare(MenuHosting.shownOn({
      "popOut": null,
      "opened": "HDMI-A-1",
      "screens": names,
      "configured": "DP-1"
    }), "HDMI-A-1", "where it opened");
    compare(MenuHosting.shownOn({
      "popOut": null,
      "opened": "DP-2",
      "screens": names,
      "configured": "DP-1"
    }), "DP-1", "that screen gone: its configured one");
    compare(MenuHosting.shownOn({
      "popOut": {
        "screen": "HDMI-A-1",
        "x": 0,
        "y": 0
      },
      "opened": "",
      "screens": names,
      "configured": "DP-1"
    }), "HDMI-A-1", "popped out: where it popped out");
    compare(MenuHosting.shownOn({
      "popOut": null,
      "opened": "HDMI-A-1",
      "atWidget": true,
      "screens": names,
      "configured": "DP-1"
    }), "", "at a widget: the free host shows nothing");
  }

  function spotParams(extra) {
    return Object.assign({
      "dragged": null,
      "popOut": null,
      "fromWidget": false,
      "session": null,
      "screen": "DP-1",
      "anchor": {
        "at": "centre",
        "x": 50,
        "y": 50
      },
      "draggable": true
    }, extra);
  }

  function session(extra) {
    return Object.assign({
      "screen": "DP-1",
      "x": 40,
      "y": 60,
      "anchor": MenuHosting.anchorKey({
        "at": "centre",
        "x": 50,
        "y": 50
      })
    }, extra);
  }

  function test_spot_choice() {
    compare(MenuHosting.spot(spotParams({})), null, "nothing: its anchor");
    compare(MenuHosting.spot(spotParams({
      "session": session({})
    })), {
      "x": 40,
      "y": 60
    }, "a bind or IPC open: its session spot");
    compare(MenuHosting.spot(spotParams({
      "session": session({}),
      "fromWidget": true
    })), null, "a widget's open: at the widget");
    compare(MenuHosting.spot(spotParams({
      "session": session({}),
      "fromWidget": true,
      "dragged": {
        "x": 5,
        "y": 6
      }
    })), {
      "x": 5,
      "y": 6
    }, "dragged since it opened: where it was dragged");
    compare(MenuHosting.spot(spotParams({
      "session": session({}),
      "popOut": {
        "screen": "DP-1",
        "x": 7,
        "y": 8
      }
    })), {
      "x": 7,
      "y": 8
    }, "popped out: the docked box's spot");
  }

  function test_session_spot_dropped() {
    compare(MenuHosting.spot(spotParams({
      "session": session({
        "screen": "HDMI-A-1"
      })
    })), null, "its screen is gone (or the menu moved screens)");
    compare(MenuHosting.spot(spotParams({
      "session": session({}),
      "anchor": {
        "at": "point",
        "x": 50,
        "y": 50
      }
    })), null, "its freeAnchor changed");
    compare(MenuHosting.spot(spotParams({
      "session": session({}),
      "draggable": false
    })), null, "no longer draggable");
  }
}
