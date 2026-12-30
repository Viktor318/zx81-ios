# ZX81 iPadre

16K-s Sinclair ZX81 az iPaden, magyar felülettel. A gépet a
[81-libretro](https://github.com/libretro/81-libretro) magja emulálja, ami
az EightyOne Windows nélküli változata. Próbaváltozat.

## Mit tud (0.2)

- A ZX81 képe és billentyűzete, a valódi gép fényképe alapján rajzolva;
  álló és fekvő mód, teljes képernyő.
- `.p`, `.81`, `.tzx` és `.t81` fájlok megnyitása, legutóbbi fájlok.
- Valódi billentyűzet is használható: a nyilak, a Backspace (RUBOUT), a Tab
  (FUNCTION) és az Esc (EDIT) is működik.
- Szünet, újraindítás.
- A ZON X-81 hangkártya hangja (a ZX81 maga néma).

Még nincs benne: joystick, áttetsző billentyűzet, beállítások,
folytatás ott, ahol abbahagytad.

## Felépítés

- `core/`: a 81-libretro fordításhoz szükséges fájljai (`23d3c04`). A saját
  módosításokat `zx81-ios` megjegyzés jelöli.
- `engine/`: C-réteg a mag és az alkalmazás között; a mag külön szálon fut.
- `App/`: a SwiftUI-alkalmazás.
- `project.yml`: ebből készíti az Xcode-projektet az `xcodegen`.
- `sources.sh`: a mag fájljai és fordítási kapcsolói.
- `test/`: próbák iPad nélkül, Linuxon is.
- `icon/`: az ikon rajza.

## Fordítás

Codemagicen, kézzel indítva:

- *ZX81 TestFlight*: aláírja és feltölti a TestFlightra (Xcode 26.6).
- *ZX81 iPad*: aláíratlan `ZX81-iPad.ipa`, például Sideloadlyhez (Xcode 16.4).

Macen, Xcode-dal:

    brew install xcodegen
    ./build-core.sh iphoneos
    xcodegen generate && open ZX81.xcodeproj

Az alkalmazáshoz iPadOS 17.4 vagy újabb kell.

## Próbák

    test/test.sh /tmp/proba program.p
    SWIFTC=swiftc test/uikit/keyboard.sh /tmp/proba

Az első a C-réteget próbálja ki (gépelés, betöltés, hibák), a második a
billentyűzet valódi Swift-kódját rajzolja ki és gépel rajta.

## Licenc

GNU General Public License, 3-as vagy újabb változat (`COPYING`). A ZX81
ROM-ja a tulajdonosa szerzői jogvédelme alatt áll. A billentyűk betűinek
körvonala a TeX Gyre Heros Condensed Bold betűkészletből való (GUST e-foundry,
GUST Font License).
