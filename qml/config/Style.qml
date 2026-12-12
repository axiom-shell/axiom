pragma Singleton
import QtQuick
import qs.services.core
import qs.components.methods

// The only place UI reads a colour, text role, icon size, radius or hairline
// from (docs/dev/ui.md). Colours are derived once per
// theme change from ThemeManager.currentTheme (`_roles`, one binding:
// StyleTokens.derive), everything else is an alias of Appearance and Widget
// shaped as roles. It reads nothing beyond Appearance, Widget, ThemeManager,
// StyleTokens, Tone and FlowColumns (pure arithmetic, for the two-column sheet
// widths), so it stays cheap on the lock screen and in the
// greeter (docs/dev/ui.md › Performance).
// A new role is a formula in StyleTokens.derive (its constants at the top,
// each with a comment), a row in tst_StyleTokens (a pair, if the role is drawn
// on a fill), a property here, a reader in the same change (the role check
// fails a role nothing reads); regenerate tests/fixtures/style/expected.json
// if the role is in it.
QtObject {
  id: root

  // -- colours (one object per theme) --

  readonly property var _roles: root._derive(ThemeManager.currentTheme, ThemeManager.defaults)

  // derive, timed: shown by `scripts/log.sh --debug`
  function _derive(themeData, defaults) {
    const started = Date.now();
    const roles = StyleTokens.derive(StyleTokens.theme(themeData, defaults));
    console.log("Style derived in", Date.now() - started, "ms");
    return roles;
  }

  // Increments whenever `_roles` changes: a Canvas puts it in its repaint key
  property int _revision: 0
  readonly property int revision: root._revision
  on_RolesChanged: root._revision++

  // Surfaces (tonal layering): surfacePage is the theme's raw background
  // (chrome touching the screen), surface the cards, surfaceSunken fields and
  // wells, surfaceRaised dropdowns and tooltips, surfaceHighest switch tracks,
  // chips and tonal buttons. surfaceSunken lies between the page and the card
  // in dark themes and is a step darker than the card in light themes
  readonly property color surfacePage: root._roles.surfacePage
  readonly property color surface: root._roles.surface
  readonly property color surfaceSunken: root._roles.surfaceSunken
  readonly property color surfaceRaised: root._roles.surfaceRaised
  readonly property color surfaceHighest: root._roles.surfaceHighest
  // A slider's trough, a meter's track and unlit segments: plain, no outline
  // (only the five trough pieces read it; a muted volume bar's trough is
  // inkHighest.divider on its highest highlight)
  readonly property color trough: root.surfaceHighest
  readonly property color text: root._roles.text
  readonly property color textMuted: root._roles.textMuted
  readonly property color textFaint: root._roles.textFaint
  readonly property color textDisabled: root._roles.textDisabled
  readonly property color textAccent: root._roles.textAccent
  readonly property color accent: root._roles.accent
  readonly property color accentContainer: root._roles.accentContainer
  // The keyboard map's source tints: the hue mixed into the card until it
  // sits at least 0.06 OKLab from surfaceSunken, surfaceHighest and the other
  // tints (StyleTokens.tintApart; Tone.distinctRgb pulls it apart, toward black
  // or white where mixing can't, on a flat theme)
  readonly property color accentTint: root._roles.accentTint
  readonly property color warningTint: root._roles.warningTint
  readonly property color errorTint: root._roles.errorTint
  readonly property color accentAlt: root._roles.accentAlt
  readonly property color success: root._roles.success
  readonly property color successText: root._roles.successText
  readonly property color successContainer: root._roles.successContainer
  readonly property color warning: root._roles.warning
  readonly property color warningText: root._roles.warningText
  readonly property color warningContainer: root._roles.warningContainer
  readonly property color error: root._roles.error
  readonly property color errorText: root._roles.errorText
  readonly property color errorContainer: root._roles.errorContainer
  readonly property color info: root._roles.info
  readonly property color infoText: root._roles.infoText
  readonly property color infoContainer: root._roles.infoContainer
  // Lines: divider, borderSubtle, borderStrong, focusRing, rail, and
  // frameStroke, the theme's raw foreground, for what joins the screen frame
  readonly property color divider: root._roles.divider
  readonly property color borderSubtle: root._roles.borderSubtle
  readonly property color borderStrong: root._roles.borderStrong
  readonly property color focusRing: root._roles.focusRing
  readonly property color rail: root._roles.rail
  readonly property color frameStroke: root._roles.frameStroke
  // State layers and washes (translucent colours); the alphas as numbers live
  // in StyleTokens
  readonly property color stateHover: root._roles.stateHover
  readonly property color statePressed: root._roles.statePressed
  readonly property color stateDrag: root._roles.stateDrag
  readonly property color stateRest: root._roles.stateRest
  readonly property color stateOnAccentHover: root._roles.stateOnAccentHover
  readonly property color stateOnAccentPressed: root._roles.stateOnAccentPressed
  readonly property color stateOnAccentRest: root._roles.stateOnAccentRest
  readonly property color scrim: root._roles.scrim
  readonly property color shadowSoft: root._roles.shadowSoft
  readonly property color veil: root._roles.veil
  readonly property color accentWash: root._roles.accentWash
  readonly property color errorWash: root._roles.errorWash
  // 8 colours: accent, accentAlt, cyan, green, yellow, orange, magenta, red
  readonly property var series: root._roles.series

  // the tone of a segmented control's track
  readonly property string segmentTrackTone: root._roles.segmentTrack

  // -- inks: what reads on each tone --

  // No property here is named on<X>: a QML property on<X> next to a property
  // <x> never takes its value (docs/dev/qml-pitfalls.md), so content on a fill reads
  // that fill's ink (inkAccent.text, not an onAccent).
  readonly property StyleInk inkPage: StyleInk {
    text: root._roles.ink.page.text
    muted: root._roles.ink.page.muted
    faint: root._roles.ink.page.faint
    accent: root._roles.ink.page.accent
    icon: root._roles.ink.page.icon
    graphic: root._roles.ink.page.graphic
    divider: root._roles.ink.page.divider
  }

  readonly property StyleInk inkSurface: StyleInk {
    text: root._roles.ink.surface.text
    muted: root._roles.ink.surface.muted
    faint: root._roles.ink.surface.faint
    accent: root._roles.ink.surface.accent
    icon: root._roles.ink.surface.icon
    graphic: root._roles.ink.surface.graphic
    divider: root._roles.ink.surface.divider
  }

  readonly property StyleInk inkSunken: StyleInk {
    text: root._roles.ink.sunken.text
    muted: root._roles.ink.sunken.muted
    faint: root._roles.ink.sunken.faint
    accent: root._roles.ink.sunken.accent
    icon: root._roles.ink.sunken.icon
    graphic: root._roles.ink.sunken.graphic
    divider: root._roles.ink.sunken.divider
  }

  readonly property StyleInk inkRaised: StyleInk {
    text: root._roles.ink.raised.text
    muted: root._roles.ink.raised.muted
    faint: root._roles.ink.raised.faint
    accent: root._roles.ink.raised.accent
    icon: root._roles.ink.raised.icon
    graphic: root._roles.ink.raised.graphic
    divider: root._roles.ink.raised.divider
  }

  readonly property StyleInk inkHighest: StyleInk {
    text: root._roles.ink.highest.text
    muted: root._roles.ink.highest.muted
    faint: root._roles.ink.highest.faint
    accent: root._roles.ink.highest.accent
    icon: root._roles.ink.highest.icon
    graphic: root._roles.ink.highest.graphic
    divider: root._roles.ink.highest.divider
  }

  readonly property StyleInk inkAccent: StyleInk {
    text: root._roles.ink.accent.text
    muted: root._roles.ink.accent.muted
    faint: root._roles.ink.accent.faint
    accent: root._roles.ink.accent.accent
    icon: root._roles.ink.accent.icon
    graphic: root._roles.ink.accent.graphic
    divider: root._roles.ink.accent.divider
  }

  readonly property StyleInk inkAccentContainer: StyleInk {
    text: root._roles.ink.accentContainer.text
    muted: root._roles.ink.accentContainer.muted
    faint: root._roles.ink.accentContainer.faint
    accent: root._roles.ink.accentContainer.accent
    icon: root._roles.ink.accentContainer.icon
    graphic: root._roles.ink.accentContainer.graphic
    divider: root._roles.ink.accentContainer.divider
  }

  readonly property StyleInk inkAccentTint: StyleInk {
    text: root._roles.ink.accentTint.text
    muted: root._roles.ink.accentTint.muted
    faint: root._roles.ink.accentTint.faint
    accent: root._roles.ink.accentTint.accent
    icon: root._roles.ink.accentTint.icon
    graphic: root._roles.ink.accentTint.graphic
    divider: root._roles.ink.accentTint.divider
  }

  readonly property StyleInk inkWarningTint: StyleInk {
    text: root._roles.ink.warningTint.text
    muted: root._roles.ink.warningTint.muted
    faint: root._roles.ink.warningTint.faint
    accent: root._roles.ink.warningTint.accent
    icon: root._roles.ink.warningTint.icon
    graphic: root._roles.ink.warningTint.graphic
    divider: root._roles.ink.warningTint.divider
  }

  readonly property StyleInk inkErrorTint: StyleInk {
    text: root._roles.ink.errorTint.text
    muted: root._roles.ink.errorTint.muted
    faint: root._roles.ink.errorTint.faint
    accent: root._roles.ink.errorTint.accent
    icon: root._roles.ink.errorTint.icon
    graphic: root._roles.ink.errorTint.graphic
    divider: root._roles.ink.errorTint.divider
  }

  readonly property StyleInk inkSuccess: StyleInk {
    text: root._roles.ink.success.text
    muted: root._roles.ink.success.muted
    faint: root._roles.ink.success.faint
    accent: root._roles.ink.success.accent
    icon: root._roles.ink.success.icon
    graphic: root._roles.ink.success.graphic
    divider: root._roles.ink.success.divider
  }

  readonly property StyleInk inkSuccessContainer: StyleInk {
    text: root._roles.ink.successContainer.text
    muted: root._roles.ink.successContainer.muted
    faint: root._roles.ink.successContainer.faint
    accent: root._roles.ink.successContainer.accent
    icon: root._roles.ink.successContainer.icon
    graphic: root._roles.ink.successContainer.graphic
    divider: root._roles.ink.successContainer.divider
  }

  readonly property StyleInk inkWarning: StyleInk {
    text: root._roles.ink.warning.text
    muted: root._roles.ink.warning.muted
    faint: root._roles.ink.warning.faint
    accent: root._roles.ink.warning.accent
    icon: root._roles.ink.warning.icon
    graphic: root._roles.ink.warning.graphic
    divider: root._roles.ink.warning.divider
  }

  readonly property StyleInk inkWarningContainer: StyleInk {
    text: root._roles.ink.warningContainer.text
    muted: root._roles.ink.warningContainer.muted
    faint: root._roles.ink.warningContainer.faint
    accent: root._roles.ink.warningContainer.accent
    icon: root._roles.ink.warningContainer.icon
    graphic: root._roles.ink.warningContainer.graphic
    divider: root._roles.ink.warningContainer.divider
  }

  readonly property StyleInk inkError: StyleInk {
    text: root._roles.ink.error.text
    muted: root._roles.ink.error.muted
    faint: root._roles.ink.error.faint
    accent: root._roles.ink.error.accent
    icon: root._roles.ink.error.icon
    graphic: root._roles.ink.error.graphic
    divider: root._roles.ink.error.divider
  }

  readonly property StyleInk inkErrorContainer: StyleInk {
    text: root._roles.ink.errorContainer.text
    muted: root._roles.ink.errorContainer.muted
    faint: root._roles.ink.errorContainer.faint
    accent: root._roles.ink.errorContainer.accent
    icon: root._roles.ink.errorContainer.icon
    graphic: root._roles.ink.errorContainer.graphic
    divider: root._roles.ink.errorContainer.divider
  }

  readonly property StyleInk inkInfo: StyleInk {
    text: root._roles.ink.info.text
    muted: root._roles.ink.info.muted
    faint: root._roles.ink.info.faint
    accent: root._roles.ink.info.accent
    icon: root._roles.ink.info.icon
    graphic: root._roles.ink.info.graphic
    divider: root._roles.ink.info.divider
  }

  readonly property StyleInk inkInfoContainer: StyleInk {
    text: root._roles.ink.infoContainer.text
    muted: root._roles.ink.infoContainer.muted
    faint: root._roles.ink.infoContainer.faint
    accent: root._roles.ink.infoContainer.accent
    icon: root._roles.ink.infoContainer.icon
    graphic: root._roles.ink.infoContainer.graphic
    divider: root._roles.ink.infoContainer.divider
  }

  // The ink of a Surface tone (`inkSurface` for an unknown one)
  function inkOf(tone) {
    switch (tone) {
    case "page":
      return root.inkPage;
    case "surface":
      return root.inkSurface;
    case "sunken":
      return root.inkSunken;
    case "raised":
      return root.inkRaised;
    case "highest":
      return root.inkHighest;
    case "accent":
      return root.inkAccent;
    case "accentContainer":
      return root.inkAccentContainer;
    case "accentTint":
      return root.inkAccentTint;
    case "warningTint":
      return root.inkWarningTint;
    case "errorTint":
      return root.inkErrorTint;
    case "success":
      return root.inkSuccess;
    case "successContainer":
      return root.inkSuccessContainer;
    case "warning":
      return root.inkWarning;
    case "warningContainer":
      return root.inkWarningContainer;
    case "error":
      return root.inkError;
    case "errorContainer":
      return root.inkErrorContainer;
    case "info":
      return root.inkInfo;
    case "infoContainer":
      return root.inkInfoContainer;
    default:
      return root.inkSurface;
    }
  }

  // A tone name as a colour (`text` for an unknown one)
  function toneColor(name) {
    switch (name) {
    case "muted":
      return root.textMuted;
    case "faint":
      return root.textFaint;
    case "disabled":
      return root.textDisabled;
    case "accent":
      return root.textAccent;
    case "onAccent":
      return root.inkAccent.text;
    case "success":
      return root.successText;
    case "warning":
      return root.warningText;
    case "error":
      return root.errorText;
    case "info":
      return root.infoText;
    default:
      return root.text;
    }
  }

  // A solid fill by tone name, for a meter or bar's fill: accent (and any
  // unknown name), success, warning, error, info
  function toneFill(name) {
    switch (name) {
    case "success":
      return root.success;
    case "warning":
      return root.warning;
    case "error":
      return root.error;
    case "info":
      return root.info;
    default:
      return root.accent;
    }
  }

  // The line colour of a trend tone (`MarketMath.trendTone`): the solid
  // success or error, faint when flat
  function trendLine(tone) {
    return tone === "success" ? root.success : tone === "error" ? root.error : root.textFaint;
  }

  // What a StyledText inside a Surface draws by default: with an `ink`,
  // text, muted, faint and accent read its key of that name; any other
  // tone, or no ink, is toneColor(tone)
  function toneOn(ink, tone) {
    if (ink) {
      switch (tone) {
      case "text":
        return ink.text;
      case "muted":
        return ink.muted;
      case "faint":
        return ink.faint;
      case "accent":
        return ink.accent;
      }
    }
    return root.toneColor(tone);
  }

  // A colour the user picked by name (a base key, a semantic name, a #hex or
  // anything Qt parses), "transparent" for none
  function resolve(name) {
    if (!name)
      return "transparent";
    const named = root._roles.names[name];
    if (named)
      return named;
    if (name.charAt(0) === "#")
      return name;
    try {
      return Qt.color(name);
    } catch (e) {
      return name;
    }
  }

  // -- shadows --

  // A shadow's colour: `look.shadowColor` (a bar's look or the BarStyle
  // section's), Automatic the theme's raw accent, not the nudged `accent`
  function shadowBaseColor(look) {
    return Qt.color(look.shadowColor ? root.resolve(look.shadowColor) : root.resolve("accent"));
  }

  // What a shadow is drawn in (shadowBaseColor). While surfaces blur, it
  // stays under Hyprland's blur threshold (Appearance.shadowAlphaMax), so
  // the blur doesn't spread into it.
  // Premultiplied, as MultiEffect blends its shadowColor: a color made
  // clearer by its alpha alone keeps its light (a glow capped to 0 still
  // drew in full, and SwayFX blurred it again on every redraw nearby).
  // Memoised per look; it reads `_roles` and the cap before the lookup, so a
  // binding that hits still depends on both (the cache is emptied in place
  // when the theme's roles changed: no handler-order dependence).
  function shadowColor(look) {
    const roles = root._roles;
    const max = Appearance.shadowAlphaMax;
    const memo = root._shadowMemo;
    if (memo.roles !== roles) {
      memo.roles = roles;
      for (const k in memo.map)
        delete memo.map[k];
    }
    const key = `${look.shadowColor}|${max}`;
    const hit = memo.map[key];
    if (hit !== undefined)
      return hit;
    const color = root.shadowBaseColor(look);
    const a = Math.min(color.a, max);
    const result = Qt.rgba(color.r * a, color.g * a, color.b * a, a);
    memo.map[key] = result;
    return result;
  }
  // mutated in place, never reassigned (a reassignment inside a binding loops)
  readonly property var _shadowMemo: ({
      "roles": null,
      "map": ({})
    })

  // -- translucency --

  // The user's surface opacity, raised to the theme's readability floor
  readonly property real surfaceAlpha: Appearance.surfaceAlpha < 1 ? Math.max(Appearance.surfaceAlpha, root._roles.alphaFloor) : 1
  // the roles of free-standing surfaces at that alpha
  readonly property color fillPage: root.surfaceAlpha < 1 ? Tone.alpha(root.surfacePage, root.surfaceAlpha) : root.surfacePage
  readonly property color fill: root.surfaceAlpha < 1 ? Tone.alpha(root.surface, root.surfaceAlpha) : root.surface
  readonly property color fillSunken: root.surfaceAlpha < 1 ? Tone.alpha(root.surfaceSunken, root.surfaceAlpha) : root.surfaceSunken
  readonly property color fillRaised: root.surfaceAlpha < 1 ? Tone.alpha(root.surfaceRaised, root.surfaceAlpha) : root.surfaceRaised
  readonly property color fillHighest: root.surfaceAlpha < 1 ? Tone.alpha(root.surfaceHighest, root.surfaceAlpha) : root.surfaceHighest
  // The edge family's alpha: the user's opacity, raised to what the bars'
  // content needs over the wallpapers (the one value for every screen and
  // the whole family, so surfaces that join never differ)
  readonly property real _edgeAlpha: Appearance.surfaceAlpha < 1 ? Math.max(Appearance.surfaceAlpha, Appearance.wallpaperEdgeFloor) : 1
  // _edgeAlpha's end value, which the bars' content colours are computed for
  readonly property real edgeAlphaSettled: Appearance.surfaceAlpha < 1 ? Math.max(Appearance.surfaceAlpha, Appearance.wallpaperEdgeTarget) : 1
  // `color` at the edge family's alpha, unless `opaque`
  function edgeFill(color, opaque) {
    return opaque || root._edgeAlpha >= 1 ? color : Tone.alpha(color, Qt.color(color).a * root._edgeAlpha);
  }

  // The smallest square a small icon button is hit at: the small control height, or what the glyph
  // needs with a gap each side
  function minHit(icon: real): real {
    return Math.max(Widget.smallHeight, icon + Widget.spacing * 2);
  }

  // -- alphas --

  // a whole disabled control
  readonly property real opacityDisabled: root._roles.opacityDisabled

  // -- text --

  readonly property int typeMicro: StyleTokens.roleSize(-3, Appearance.baseFontSize, Widget.contentSize / 100)
  readonly property int typeCaption: StyleTokens.roleSize(-2, Appearance.baseFontSize, Widget.contentSize / 100)
  readonly property int typeBody: Appearance.fontSize
  readonly property int typeLabel: Appearance.fontSize
  readonly property int typeTitle: Appearance.fontSizeBy(2)
  readonly property int typeHeadline: Appearance.fontSizeBy(4)
  readonly property int typeDisplay: Appearance.fontSizeBy(14)
  readonly property int weightNormal: Font.Normal
  readonly property int weightMedium: Font.Medium
  readonly property int weightStrong: Font.DemiBold

  readonly property StyleTextRole roleMicro: StyleTextRole {
    size: root.typeMicro
    weight: Font.Medium
    tone: "muted"
    overflow: "line"
  }
  readonly property StyleTextRole roleCaption: StyleTextRole {
    size: root.typeCaption
    weight: Font.Normal
    tone: "muted"
    overflow: "wrap"
  }
  readonly property StyleTextRole roleBody: StyleTextRole {
    size: root.typeBody
    weight: Font.Normal
    tone: "text"
    overflow: "wrap"
  }
  readonly property StyleTextRole roleLabel: StyleTextRole {
    size: root.typeLabel
    weight: Font.Medium
    tone: "text"
    overflow: "line"
  }
  readonly property StyleTextRole roleTitle: StyleTextRole {
    size: root.typeTitle
    weight: Font.DemiBold
    tone: "text"
    overflow: "line"
  }
  readonly property StyleTextRole roleHeadline: StyleTextRole {
    size: root.typeHeadline
    weight: Font.DemiBold
    tone: "text"
    overflow: "line"
  }
  readonly property StyleTextRole roleDisplay: StyleTextRole {
    size: root.typeDisplay
    weight: Font.Normal
    tone: "text"
    overflow: "none"
  }

  // A text role by name (`body` for an unknown one)
  function textRole(name) {
    switch (name) {
    case "micro":
      return root.roleMicro;
    case "caption":
      return root.roleCaption;
    case "body":
      return root.roleBody;
    case "label":
      return root.roleLabel;
    case "title":
      return root.roleTitle;
    case "headline":
      return root.roleHeadline;
    case "display":
      return root.roleDisplay;
    default:
      return root.roleBody;
    }
  }

  // -- icons --

  readonly property int iconXs: Appearance.fontSizeBy(-2)
  readonly property int iconSm: Appearance.fontSize
  readonly property int iconMd: Appearance.fontSizeBy(4)
  readonly property int iconLg: Appearance.fontSizeBy(10)
  readonly property int iconXl: Appearance.fontSizeBy(18)

  // An icon size by role name (`sm` for an unknown one)
  function iconSize(name) {
    switch (name) {
    case "xs":
      return root.iconXs;
    case "md":
      return root.iconMd;
    case "lg":
      return root.iconLg;
    case "xl":
      return root.iconXl;
    default:
      return root.iconSm;
    }
  }

  // -- shape --

  // what touches the screen
  readonly property int radiusOuter: Appearance.borderRadius
  // cards, controls, fields, buttons
  readonly property int radius: Widget.radius
  // never square unless the user chose square
  readonly property int radiusMin: Math.min(Widget.radius, Widget.px(3))
  // a highlight inset inside a control or row
  readonly property int radiusInner: StyleTokens.concentric(Widget.radius, Widget.spacing, root.radiusMin)
  // the radius of a shape inset by `inset` inside an `outer` one (UI calls this, not StyleTokens)
  function concentric(outer: real, inset: real): real {
    return StyleTokens.concentric(outer, inset, root.radiusMin);
  }
  // 0 turns outlines off (tonal layering remains)
  readonly property int hairline: Appearance.borderWidth
  // row dividers always draw: they separate content, not surfaces
  readonly property int dividerWidth: 1
  readonly property int focusWidth: Math.max(2, Appearance.borderWidth + 1)

  // -- spacing --

  readonly property int space1: Widget.spacing
  readonly property int space2: Widget.spacing * 2
  readonly property int space3: Widget.padding
  readonly property int space4: Widget.cardPadding
  readonly property int space5: Widget.padding * 2
  // the gap between two cards, down and across: the settings page's
  readonly property int cardGap: root.space2
  // a settings row's least height
  readonly property int rowHeight: Widget.height + Widget.smallPadding * 2
  readonly property int rowPadding: Widget.smallPadding
  // how far a row's hover layer reaches past its content
  readonly property int rowBleed: Widget.smallPadding
  // a list entry row's height (ListEntryRow and the lists that reserve its room)
  readonly property int listRowHeight: Widget.height + Widget.padding
  // a draggable or listed chip's row height (bar lanes, grid drag chips, keybind rows)
  readonly property real chipRowHeight: Widget.height + Widget.padding / 2
  // the width a flow column aims for. fixed px: a distance on screen, the
  // gap the eye travels from a label to its control (not on the Content
  // size: a larger Content size on a wide screen still gets more columns)
  readonly property int columnTarget: 560
  // a flow column is never narrower: about the commonest screen's row column
  readonly property int columnMin: Widget.textPx(400)
  readonly property int columnLeast: 2
  readonly property int columnMax: 4
  // the room an inspector sheet's body takes beside its cards: its padding
  // either side and its scroll lane (the Widget.px(12) of
  // StyledScrollView.qml:32: change both together)
  readonly property int _sheetRoom: Widget.padding * 2 + Widget.px(12)
  // the least width of an inspector sheet whose cards take two flow columns
  // (GroupColumns); a host caps it
  readonly property int twoColumnSheetMin: FlowColumns.widthFor(2, root.columnTarget, root.columnMin, root.cardGap) + root._sheetRoom
  // a sheet of two flow columns whose cards are each as wide as a one-column
  // sheet's (columnTarget wide): the bar editor's widget column
  readonly property int twoColumnSheetTarget: 2 * root.columnTarget + root.cardGap - root._sheetRoom

  // -- motion --

  // how far a streamed card or a list row slides in
  readonly property int enterOffset: Widget.px(8)
  // behaviour timing: the skeleton shimmer
  readonly property int shimmerPeriod: 1200
}
