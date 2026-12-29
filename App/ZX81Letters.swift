/* ZX81Letters.swift: The lettering of the keys of the ZX81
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

import UIKit

/* The letters on the keys. Those of the machine are of the old, condensed
   Helvetica, which the iPad doesn't have: the condensed letters of Helvetica
   Neue are narrower and less round. The outlines are those of TeX Gyre Heros
   Condensed Bold by the GUST e-foundry, under the GUST Font License. */
enum ZX81Letters {
  /* The height of a capital in the outlines */
  private static let height: CGFloat = 718

  private struct Letter {
    let width: CGFloat
    let steps: [(kind: Substring, points: [CGPoint])]

    init(width: Int, path: String) {
      self.width = CGFloat(width)
      var steps: [(kind: Substring, points: [CGPoint])] = []
      var x: CGFloat?
      for word in path.split(whereSeparator: { $0 == " " || $0 == "\n" }) {
        guard let number = Int(word) else {
          steps.append((word, []))
          continue
        }
        if let first = x {
          steps[steps.count - 1].points.append(
            CGPoint(x: first, y: CGFloat(number)))
          x = nil
        } else {
          x = CGFloat(number)
        }
      }
      self.steps = steps
    }
  }

  private static let letters = outlines.mapValues {
    Letter(width: $0.width, path: $0.path)
  }

  /* middle: of what can be seen of the text; base: the base line; height: of
     the capitals */
  static func path(_ text: String, middle: CGFloat, base: CGFloat,
                   height: CGFloat) -> UIBezierPath {
    var steps: [(kind: Substring, points: [CGPoint])] = []
    var x: CGFloat = 0
    for letter in text.compactMap({ letters[$0] }) {
      for step in letter.steps {
        steps.append((step.kind, step.points.map {
          CGPoint(x: x + $0.x, y: $0.y)
        }))
      }
      x += letter.width
    }

    let path = UIBezierPath()
    let all = steps.flatMap { $0.points.map { $0.x } }
    guard let left = all.min(), let right = all.max() else { return path }
    let scale = height / self.height
    for step in steps {
      let points = step.points.map {
        CGPoint(x: middle + ($0.x - (left + right) / 2) * scale,
                y: base - $0.y * scale)
      }
      switch (step.kind, points.count) {
      case ("M", 1): path.move(to: points[0])
      case ("L", 1): path.addLine(to: points[0])
      case ("C", 3):
        path.addCurve(to: points[2], controlPoint1: points[0],
                      controlPoint2: points[1])
      default: path.close()
      }
    }
    return path
  }

  /* As in PostScript: M: move, L: line, C: curve, Z: close */
  private static let outlines: [Character: (width: Int, path: String)] = [
    "0": (456, """
      M 430 346 C 430 514 401 710 231 710 C 94 710 26 603 26 343 C 26 99
      92 -19 228 -19 C 362 -19 430 92 430 346 Z M 312 346 C 312 156 291
      93 228 93 C 166 93 144 156 144 336 C 144 538 164 598 229 598 C 291
      598 312 534 312 346 Z
      """),
    "1": (456, """
      M 310 0 L 310 710 L 216 710 C 210 629 161 587 73 587 L 57 587 L 57
      489 L 196 489 L 196 0 Z
      """),
    "2": (456, """
      M 419 0 L 419 123 L 166 123 C 179 150 190 161 255 218 C 335 287
      335 287 349 303 C 396 355 418 415 418 487 C 418 619 337 710 219
      710 C 103 710 28 635 28 459 L 139 459 C 139 554 164 592 221 592 C
      270 592 303 551 303 488 C 303 433 279 392 212 331 C 60 200 27 143
      21 0 Z
      """),
    "3": (456, """
      M 423 210 C 423 294 393 350 334 376 C 383 407 405 450 405 516 C
      405 633 332 710 221 710 C 105 710 39 636 32 482 L 139 482 C 140
      560 165 598 217 598 C 262 598 290 562 290 504 C 290 441 259 411
      193 411 L 175 411 L 175 311 C 270 310 305 282 305 208 C 305 139
      270 93 218 93 C 166 93 136 135 135 209 L 135 218 L 22 218 C 28 50
      101 -19 222 -19 C 341 -19 423 74 423 210 Z
      """),
    "4": (456, """
      M 431 157 L 431 265 L 366 265 L 366 710 L 236 710 L 22 277 L 22
      157 L 252 157 L 252 0 L 366 0 L 366 157 Z M 255 265 L 107 265 L
      255 574 Z
      """),
    "5": (456, """
      M 423 237 C 423 371 349 465 244 465 C 204 465 177 454 142 426 L
      163 580 L 400 580 L 400 698 L 80 698 L 40 308 L 142 302 C 160 337
      183 353 217 353 C 271 353 305 304 305 225 C 305 146 270 93 217 93
      C 170 93 144 124 137 190 L 22 190 C 32 53 107 -19 216 -19 C 341
      -19 423 83 423 237 Z
      """),
    "6": (456, """
      M 426 234 C 426 368 354 459 247 459 C 197 459 166 442 137 397 C
      146 542 173 598 234 598 C 273 598 295 576 300 530 L 414 530 C 395
      660 338 710 235 710 C 103 710 25 594 25 341 C 25 100 93 -19 231
      -19 C 347 -19 426 84 426 234 Z M 311 226 C 311 144 280 93 230 93 C
      177 93 140 148 140 225 C 140 300 174 347 227 347 C 278 347 311 299
      311 226 Z
      """),
    "7": (456, """
      M 433 591 L 433 698 L 22 698 L 22 575 L 310 575 C 186 404 114 206
      102 0 L 220 0 C 234 225 302 414 433 591 Z
      """),
    "8": (456, """
      M 430 214 C 430 295 407 339 343 382 C 390 415 410 458 410 523 C
      410 634 335 710 227 710 C 118 710 44 632 44 516 C 44 451 64 411
      115 377 C 52 337 26 287 26 203 C 26 67 104 -19 226 -19 C 348 -19
      430 75 430 214 Z M 300 510 C 300 457 272 422 229 422 C 186 422 154
      460 154 512 C 154 564 184 598 231 598 C 272 598 300 562 300 510 Z
      M 312 206 C 312 139 278 93 228 93 C 177 93 144 137 144 206 C 144
      274 176 316 228 316 C 278 316 312 271 312 206 Z
      """),
    "9": (456, """
      M 428 354 C 428 591 359 710 223 710 C 101 710 25 614 25 462 C 25
      325 96 233 202 233 C 254 233 287 251 314 296 C 308 140 271 93 216
      93 C 179 93 159 114 150 164 L 37 164 C 50 45 120 -19 215 -19 C 355
      -19 428 120 428 354 Z M 310 468 C 310 392 277 345 223 345 C 169
      345 140 390 140 474 C 140 551 171 595 225 595 C 277 595 310 546
      310 468 Z
      """),
    "A": (592, """
      M 576 0 L 368 718 L 226 718 L 16 0 L 146 0 L 187 148 L 404 148 L
      442 0 Z M 370 271 L 220 271 L 296 559 Z
      """),
    "B": (592, """
      M 549 216 C 549 296 524 351 458 387 C 509 418 530 460 530 531 C
      530 647 461 718 348 718 L 62 718 L 62 0 L 311 0 C 413 0 457 15 498
      64 C 532 105 549 157 549 216 Z M 426 225 C 426 159 393 123 331 123
      L 180 123 L 180 315 L 337 315 C 393 315 426 282 426 225 Z M 412
      519 C 412 466 380 437 324 437 L 180 437 L 180 595 L 321 595 C 384
      595 412 571 412 519 Z
      """),
    "C": (592, """
      M 561 246 L 438 246 C 416 149 375 111 308 111 C 216 111 161 203
      161 356 C 161 514 217 607 312 607 C 381 607 418 568 438 483 L 561
      483 C 544 643 443 737 309 737 C 141 737 36 591 36 357 C 36 124 139
      -19 306 -19 C 438 -19 526 62 561 246 Z
      """),
    "D": (592, """
      M 562 374 C 562 592 474 718 322 718 L 62 718 L 62 0 L 317 0 C 479
      0 562 163 562 374 Z M 437 370 C 437 214 387 123 302 123 L 182 123
      L 182 595 L 300 595 C 397 595 437 514 437 370 Z
      """),
    "E": (547, """
      M 509 0 L 509 127 L 182 127 L 182 313 L 470 313 L 470 440 L 182
      440 L 182 591 L 495 591 L 495 718 L 62 718 L 62 0 Z
      """),
    "F": (501, """
      M 481 591 L 481 718 L 62 718 L 62 0 L 185 0 L 185 302 L 444 302 L
      444 429 L 185 429 L 185 591 Z
      """),
    "G": (638, """
      M 585 0 L 585 387 L 338 387 L 338 265 L 476 265 C 448 147 396 108
      327 108 C 222 108 161 198 161 354 C 161 514 225 614 327 614 C 392
      614 447 565 459 495 L 583 495 C 562 651 462 737 324 737 C 148 737
      36 588 36 354 C 36 131 145 -19 306 -19 C 385 -19 432 8 490 90 L
      503 0 Z
      """),
    "H": (592, """
      M 534 0 L 534 718 L 411 718 L 411 446 L 181 446 L 181 718 L 58 718
      L 58 0 L 181 0 L 181 323 L 411 323 L 411 0 Z
      """),
    "I": (228, """
      M 175 0 L 175 718 L 52 718 L 52 0 Z
      """),
    "J": (456, """
      M 397 208 L 397 718 L 274 718 L 274 208 C 274 131 256 104 205 104
      C 147 104 133 135 133 271 L 18 271 C 18 159 24 111 45 70 C 73 12
      128 -18 207 -18 C 335 -18 397 56 397 208 Z
      """),
    "K": (592, """
      M 592 0 L 338 424 L 578 718 L 419 718 L 194 426 L 194 718 L 71 718
      L 71 0 L 194 0 L 194 243 L 251 315 L 434 0 Z
      """),
    "L": (501, """
      M 478 0 L 478 130 L 185 130 L 185 718 L 62 718 L 62 0 Z
      """),
    "M": (683, """
      M 627 0 L 627 718 L 450 718 L 344 148 L 236 718 L 57 718 L 57 0 L
      171 0 L 171 609 L 280 0 L 401 0 L 513 609 L 513 0 Z
      """),
    "N": (592, """
      M 536 0 L 536 718 L 422 718 L 422 214 L 186 718 L 57 718 L 57 0 L
      171 0 L 171 515 L 414 0 Z
      """),
    "O": (638, """
      M 602 359 C 602 598 486 737 323 737 C 150 737 36 600 36 358 C 36
      124 146 -19 319 -19 C 488 -19 602 120 602 359 Z M 479 362 C 479
      203 419 108 319 108 C 219 108 159 203 159 361 C 159 516 220 610
      321 610 C 416 610 479 514 479 362 Z
      """),
    "P": (547, """
      M 514 495 C 514 630 442 718 331 718 L 62 718 L 62 0 L 185 0 L 185
      260 L 326 260 C 440 260 514 353 514 495 Z M 391 492 C 391 418 361
      383 299 383 L 185 383 L 185 595 L 283 595 C 360 595 391 566 391
      492 Z
      """),
    "Q": (638, """
      M 604 29 L 540 103 C 584 179 602 251 602 358 C 602 598 488 737 319
      737 C 149 737 36 597 36 359 C 36 120 150 -19 318 -19 C 373 -19 418
      -5 470 29 L 539 -52 Z M 479 359 C 479 297 471 253 452 205 L 389
      276 L 326 195 L 385 127 C 362 114 343 108 318 108 C 219 108 159
      204 159 363 C 159 514 221 610 319 610 C 418 610 479 514 479 359 Z
      """),
    "R": (592, """
      M 555 0 L 555 19 C 532 30 529 48 529 128 C 529 279 517 310 454 344
      C 517 374 545 438 545 514 C 545 638 472 718 359 718 L 62 718 L 62
      0 L 182 0 L 182 280 L 309 280 C 382 280 405 275 405 144 C 405 76
      410 41 419 0 Z M 422 498 C 422 432 392 402 327 402 L 182 402 L 182
      595 L 336 595 C 391 595 422 560 422 498 Z
      """),
    "S": (547, """
      M 516 214 C 516 320 472 376 362 409 L 218 452 C 173 465 156 486
      156 527 C 156 581 196 614 261 614 C 334 614 370 581 379 505 L 497
      505 C 488 655 406 737 265 737 C 125 737 41 652 41 512 C 41 402 70
      350 228 305 L 291 287 C 374 263 398 243 398 196 C 398 138 354 104
      278 104 C 196 104 155 142 150 221 L 32 221 C 37 62 127 -19 277 -19
      C 425 -19 516 70 516 214 Z
      """),
    "T": (501, """
      M 490 591 L 490 718 L 11 718 L 11 591 L 189 591 L 189 0 L 312 0 L
      312 591 Z
      """),
    "U": (592, """
      M 534 251 L 534 718 L 409 718 L 409 245 C 409 156 369 108 295 108
      C 224 108 184 160 184 252 L 184 718 L 59 718 L 59 242 C 59 76 145
      -19 295 -19 C 451 -19 534 75 534 251 Z
      """),
    "V": (547, """
      M 531 718 L 403 718 L 275 170 L 148 718 L 16 718 L 214 0 L 331 0 Z
      """),
    "W": (774, """
      M 762 718 L 637 718 L 540 187 L 452 718 L 321 718 L 239 187 C 226
      286 214 353 144 718 L 13 718 L 180 0 L 294 0 L 319 142 L 386 565 L
      478 0 L 596 0 Z
      """),
    "X": (547, """
      M 535 0 L 343 373 L 523 718 L 381 718 L 273 486 L 168 718 L 22 718
      L 201 367 L 11 0 L 155 0 L 273 245 L 385 0 Z
      """),
    "Y": (547, """
      M 535 718 L 396 718 L 279 406 L 157 718 L 12 718 L 215 271 L 215 0
      L 338 0 L 338 269 Z
      """),
    "Z": (501, """
      M 481 0 L 481 127 L 170 127 L 479 600 L 479 718 L 28 718 L 28 591
      L 325 591 L 20 127 L 20 0 Z
      """),
  ]
}
