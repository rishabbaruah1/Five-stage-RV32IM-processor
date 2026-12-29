# Contributing

## Before a commit

```bash
make style          # needs pip install -r requirements-dev.txt and scripts/install_verible.sh
make check          # lint, self-tests, all tests, firmware
```

For a change in `rtl/`, also run `make route` and `make gate-sim`. They need `scripts/install_open_fpga.sh` once.
For a change in the boot loader or `scripts/board.py`, run `make board-test`.

## Conventions

| Topic | Rule |
| --- | --- |
| Commits | One change each, with a type: `feat`, `fix`, `perf`, `test`, `build`, `ci`, `docs`, `style`, `chore`. The body gives the reason |
| SystemVerilog | Two spaces, 100 columns, `_i` and `_o` on ports, `UPPER_CASE` constants. Warnings are errors |
| C | clang-format with the settings of the repository. No heap and no standard library |
| Python | Ruff. Python 3.9 or newer, standard library only, except in `scripts/media` |
| Comments | Say why, or what the code cannot show. Not what it does line by line |

## Tests

- Add each test to `tb/tests.json` with its own ID and purpose. The
  [counting rules](docs/acceptance-criteria.md#ac-3-counting-tests) say when it counts.
- Show that a new test can fail: break the design on purpose and watch it.
- A bug fix comes with the test that would have found the bug.

## Numbers in documents

Each number names its source: simulated, estimated, routed with nextpnr, reported by Vivado, or measured on a board.
Commit the data under `docs/evidence/` with the command and the commit that produced it.
