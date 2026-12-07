# saferoute_valhalla

iOS-Brücke zu [`valhalla-mobile`](https://github.com/Rallista/valhalla-mobile) (MIT) für SafeRoute, Issue #17.

- Kanal `saferoute/valhalla`, gleiche Methoden wie Android (`MainActivity.kt`): `configure`, `route`, `release`
- Eingebunden über Swift Package Manager, daher **mindestens iOS 16.4** (Vorgabe von `valhalla-mobile`)
- Kachelformat: Valhalla 3.9.2 (`valhalla-mobile` 0.6.6), passend zu `appValhallaVersion`
