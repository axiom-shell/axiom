import QtQuick
import QtTest
import qs.components.methods.bar

TestCase {
  name: "BarLayout"

  function test_fit_radii() {
    // Room for both: unchanged
    compare(BarLayout.fitRadii(60, 28, 27), {
      "fillet": 28,
      "corner": 27
    });
    // 55 in 33: both by 0.6, meeting in one curve
    const fit = BarLayout.fitRadii(33, 28, 27);
    fuzzyCompare(fit.fillet, 16.8, 1e-9);
    fuzzyCompare(fit.corner, 16.2, 1e-9);
    // The ratio holds for unequal radii, and no room is none
    const uneven = BarLayout.fitRadii(10, 30, 10);
    fuzzyCompare(uneven.fillet, 7.5, 1e-9);
    fuzzyCompare(uneven.corner, 2.5, 1e-9);
    compare(BarLayout.fitRadii(-4, 28, 27), {
      "fillet": 0,
      "corner": 0
    });
  }
}
