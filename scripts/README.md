# scripts

Helper scripts. Run them from the project folder.

## tiles.py

Checks and previews the 8x8 art in `assets/`. Previews need Pillow (`pip install pillow`).

```
python scripts/tiles.py check    # every tile file has the right number of tiles, maze is 28 x 31
python scripts/tiles.py sheet    # build/tiles.png: every tile by global ID
python scripts/tiles.py maze     # build/maze.png: rtl/game/maze.hex drawn with the tiles
```

`check` also prints the pellet count of the maze, which is what `maze_map`'s
`TOTAL_PELLETS` has to be (set in `rtl/top.sv`).

If you add tiles, update the ID ranges in `TILE_FILES` here and in `rtl/video/art_rom.sv`.
