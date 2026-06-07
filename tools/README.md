# tools

## Build pipeline
`build.sh <game>` resolves PICO-8 `#include` directives and minifies a game's
`.p8` into `games/<game>/build/` (both `.p8` text and `.p8.png` distributable).

## Setup (shrinko8)
```bash
git clone https://github.com/thisismypassport/shrinko8 tools/shrinko8
# or set SHRINKO8=/path/to/shrinko8.py
```

The source `.p8` per game is canonical. Everything in `build/` is generated
and git-ignored.
