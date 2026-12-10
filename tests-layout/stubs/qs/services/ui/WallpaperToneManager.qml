pragma Singleton
import QtQuick

// Stand-in for the shell's WallpaperToneManager in the layout harness: no
// wallpaper region measured.
QtObject {
  function regionOn(monitor, band, blur, flag) {
    return null;
  }
}
