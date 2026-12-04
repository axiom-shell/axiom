pragma ComponentBehavior: Bound
import QtQuick

import qs.config
import qs.components.methods

// A copy of an AttachedSurface's shape, its geometry bound live to the
// source's (sliding with it: its own slide runs with the source's
// `active`): its fill in `fillColor` and its stroke in `mirrorStroke`,
// which the backing window sets for each capture it draws one into
// (BlurBackingWindow's Copies.draws; a stroke left out where the source
// leaves it open, strokeHoles); `mirrorStroke` stays transparent unless it
// does, as a bar's pills cast their shadow from black ones (BarContainer).
AttachedSurface {
  id: root

  // (null for a moment while its owner is torn down, as on a reload: it
  // draws nothing then)
  required property AttachedSurface source

  mirror: true
  visible: root.source !== null
  width: root.source?.width ?? 0
  height: root.source?.height ?? 0
  edge: root.source?.edge ?? ScreenEdge.Top
  active: root.source?.active ?? false
  animationDuration: root.source?.animationDuration ?? Appearance.animNormal
  boxWidth: root.source?.boxWidth ?? 0
  boxHeight: root.source?.boxHeight ?? 0
  boxStart: root.source?.boxStart ?? 0
  connectorGap: root.source?.connectorGap ?? 0
  startJoined: root.source?.startJoined ?? false
  endJoined: root.source?.endJoined ?? false
  startFlush: root.source?.startFlush ?? false
  endFlush: root.source?.endFlush ?? false
  flushStartThrough: root.source?.flushStartThrough ?? true
  flushEndThrough: root.source?.flushEndThrough ?? true
  detached: root.source?.detached ?? false
  detachedOffset: root.source?.detachedOffset ?? 0
  fade: root.source?.fade ?? false
  opacity: root.source?.hostOpacity ?? 1
  backfill: root.source?.backfill ?? 0
  joinBackfill: root.source?.joinBackfill ?? 0
  straight: root.source?.straight ?? false
  straightJoins: root.source?.straightJoins ?? false
  startStraightJoin: root.source?.startStraightJoin ?? straightJoins
  endStraightJoin: root.source?.endStraightJoin ?? straightJoins
  attachFilletRadius: root.source?.attachFilletRadius ?? filletRadius
  startAttachFilletRadius: root.source?.startAttachFilletRadius ?? attachFilletRadius
  endAttachFilletRadius: root.source?.endAttachFilletRadius ?? attachFilletRadius
  startCornerRadius: root.source?.startCornerRadius ?? 0
  endCornerRadius: root.source?.endCornerRadius ?? 0
  startNearRadius: root.source?.startNearRadius ?? 0
  endNearRadius: root.source?.endNearRadius ?? 0
  fillColor: root.source?.fillColor ?? "transparent"
  fillPath: root.source?.fillPath ?? ""
  strokePath: root.source?.strokePath ?? ""
}
