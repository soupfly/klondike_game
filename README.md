# klondike_game
A solitaire game using the Love2d framework

I always wanted to make a solitaire game from scratch and this is the project. All the graphics were made by me using open source software such as Inkscape and Gimp.

## Playing

You need [LÖVE 11](https://love2d.org). From this folder:

    love .

* Drag cards with the left mouse button. A gold outline shows where a card will land.
* Click the stock (top right) to turn over cards. Click the empty stock to put the waste back.
* Double-click a card to send it where it fits (ace slots first). Right-click sends it to an ace slot only.
* Once every card is face up and the stock is empty, the game finishes itself.
* **U** or **Ctrl+Z** undo · **N** new game · **3** switch between draw one and draw three · **F11** fullscreen · **Esc** quit

The window can be resized; the board scales to fit. The Undo, New game and Draw buttons do the same as the keys.

### On a phone

Download [Klondike-1.0.apk](https://github.com/soupfly/klondike_game/releases/latest/download/Klondike-1.0.apk), open it and allow installing from that source when Android asks.

Or, with **LÖVE for Android** from the Play Store, download [klondike.love](https://github.com/soupfly/klondike_game/releases/latest/download/klondike.love) and open it with LÖVE.

Drag cards with your finger and double-tap a card to send it where it fits.

To make the file yourself:

    zip -9 klondike.love *.lua background.png tileset.png LICENSE

## Code

| File | What it does |
| --- | --- |
| `main.lua` | window, mouse and keys, animation, drawing the board and the win screen |
| `game.lua` | the 13 piles, dealing, moves, the stock, undo, auto-finish, winning |
| `rules.lua` | which cards can be picked up and where they can go |
| `deck.lua` | the 52 cards and a fair (Fisher-Yates) shuffle |
| `layout.lua` | slot positions on the 1920x1440 board, fanning rows, hit tests, drop targets |
| `draw.lua` | cuts `tileset.png` into pieces and draws cards |
| `tools.lua` | developer checks, not used in normal play |

Developer checks:

    love . --test          # a bot plays 300 games and checks the rules after every move
    love . --shot DIR      # saves screenshots of a few game states into DIR
