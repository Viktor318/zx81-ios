/* Texts.swift: The words of the application in Hungarian
   Copyright (c) 2026 Viktor (GitHub: Viktor318)

   This program is free software; you can redistribute it and/or modify
   it under the terms of the GNU General Public License as published by
   the Free Software Foundation; either version 3 of the License, or
   (at your option) any later version.

   This program is distributed in the hope that it will be useful,
   but WITHOUT ANY WARRANTY; without even the implied warranty of
   MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
   GNU General Public License for more details.

   You should have received a copy of the GNU General Public License
   along with this program.  If not, see <https://www.gnu.org/licenses/>.
*/

import Foundation

let hungarian = Locale.preferredLanguages.first?.hasPrefix("hu") ?? false

/* The words are those of the shared glossary of the Hungarian editions */
private let texts: [String: String] = [
  "Open": "Megnyitás",
  "Open a file": "Fájl megnyitása",
  "Recent files": "Legutóbbi fájlok",
  "Clear the list": "Lista törlése",
  "Keyboard": "Billentyűzet",
  "Pause": "Szünet",
  "Continue": "Folytatás",
  "Paused": "Szünet",
  "Full screen": "Teljes képernyő",
  "Leave full screen": "Kilépés a teljes képernyőből",
  "More": "Egyebek",
  "Reset": "Újraindítás",
  "About": "Névjegy",
  "OK": "OK",
  "Cancel": "Mégse",
  "Error": "Hiba",
  "The file is no longer there: %@": "A fájl már nincs ott: %@",
  "The file couldn't be read: %@": "A fájl nem olvasható: %@",
  "This isn't a program for the ZX81: %@": "Ez nem ZX81-program: %@",
  "This program needs more than 16K of memory: %@":
    "Ehhez a programhoz 16K-nál több memória kell: %@",
  "The ZX81 couldn't be started.": "A ZX81 nem indult el.",
  "ZX81 for the iPad": "ZX81 iPadre",
  "Version %@": "%@ változat",
  "Hungarian edition for the iPad, test version":
    "Magyar kiadás iPadre, próbaváltozat",
  "Application": "Alkalmazás",
  "Core": "Mag",
  "Built": "Összeállítás",
  "System": "Rendszer",
  "Copy these data": "Adatok másolása",
  "Copied": "Másolva",
  "Free software under the GNU General Public License, version 3 or later, without any warranty.":
    "Szabad szoftver a GNU General Public License 3-as vagy újabb változata szerint, mindenféle garancia nélkül.",
  "The ROM of the ZX81 is the copyright of its owner.":
    "A ZX81 ROM-ja a tulajdonosa szerzői jogvédelme alatt áll.",
  "Source code": "Forráskód",
  "Licence": "Licenc",
]

func T(_ english: String) -> String {
  hungarian ? texts[english] ?? english : english
}
