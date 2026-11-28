# Murdoku

Generates German Murdoku puzzles (murder mystery meets Sudoku, after Manuel Garand's puzzle type) as a print-ready A4 PDF:
the case on the front, the solution on the back. Print duplex, flip on the long edge.

    bin/setup
    bin/run -n 10 -s 6 -o murdoku.pdf   # ten 6×6 cases, numbers 1–10
    bin/run -f 42                       # case 42 only; the number seeds the generator
    bin/run -n 5 -d schwer              # sehr-leicht, leicht, mittel, schwer (or very-easy … hard); default mixed
    bin/run -d leicht -e Eline          # the reader is the detective in every story; default Eline
    bin/check

## Rules printed on every case

Every row and column holds exactly one person, the victim included. People sit in armchairs, lie on beds and stand on carpets,
never on tables, plants or chests of drawers. People go by first name only. "Neben" means orthogonally adjacent within the same room. The murderer is the only
person who was alone with the victim in a room.

No clue mentions the victim: where the body lay follows from the free row and column and the murderer rule.
Each room is furnished from its own list (beds only in bedrooms and the suite). The furniture pictures in
`assets/moebel` are cut from the "Top-Down Furniture Icon Collection" sheet supplied by the user.

## How a case is made

1. Split the grid into rectangular rooms and furnish them at random.
2. Place everyone on walkable cells, one per row and column, with exactly one suspect in the victim's room.
3. Ask the backtracking solver for two solutions. While it finds a rival, add a true clue that the rival breaks.
4. Drop every clue the others already imply, so the remaining set is minimal and the solution unique.
5. Rate it like a person would solve it (see below). Too hard: add the first clue that eases it without
   overshooting. Too easy: start over.

## Difficulty

A second solver works with candidate cells instead of search: rows and columns, clues against what is already
known, and "someone must be with the victim". When that stalls it tries one assumption at a time ("if Anna sat
here, Beat would have nowhere left") and keeps the eliminations.

| Stufe       | Single assumptions needed |
|-------------|---------------------------|
| sehr leicht | none                      |
| leicht      | 1–2                       |
| mittel | 3–5                       |
| schwer | 6–10                      |

Cases that need more than ten, or nested assumptions, are not printed.
The same case number gives a different case per difficulty.

## The back side

The rater records why each person ends up in their cell (clues, occupied rows and columns, "only she still fits
in row 4", "someone must be with the victim", refuted assumptions). That path is printed as numbered "weil"
sentences under the solved grid.

Sizes 4–9 work; 9×9 takes several seconds per case.
