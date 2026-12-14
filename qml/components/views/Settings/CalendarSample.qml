pragma ComponentBehavior: Bound
import QtQuick
import qs.components.content.parts.calendar

// The Calendar tile's picture: this month's days, with no header and no
// events (MonthGrid asks CalendarManager for months only with events).
MonthGrid {
  showHeader: false
  showEvents: false
  enabled: false
}
