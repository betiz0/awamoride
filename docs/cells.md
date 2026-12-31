# Cells

The `cell` tool runs a piece of Almide once and keeps what it defines for later cells. It
takes the way of writing from `almide repl`, not its way of running: the REPL runs every
earlier `let` again for each line, so a commit bound to a name would be made again each
time the name is read.

It is not among the tools every conversation has. `"tools": ["cell"]` in
`~/.config/comide/settings.json` enables it, and `reference` with it; to enable every tool,
see the README's Tools section.

| in a cell, at the left edge | afterwards |
|---|---|
| `import`, `type`, `fn` | kept as source; one of the same name replaces it |
| `let x: T = ...`, `var x: T = ...` | the value is kept, and read back by a cell that names it |
| `let x = ...` | gone when the cell ends |
| the last expression | printed |

- A value is kept as JSON through Almide's `Codec`: Int, Float, String, Bool, Value, List,
  Option, and types declared `: Codec`. Map, Set, tuples, Bytes, Result and functions are
  not kept; the cell still runs and says so.
- The compiler checks the whole cell before any of it runs.
- A cell that fails while it runs keeps nothing. What it had already done stays done.
- Each cell is a process, run by `almide run --target wasm` from the project's root. No
  rustc, Node or Bun is needed.
- A cell can start any program and write any file, so it is asked about as a shell command
  is. Settings' rules name it `cell`: a rule that denies a `shell` command does not see
  the same program started from a cell. It is not offered in a `--confined` session.

Not there yet: calling comide's tools or another model from inside a cell, and keeping the
values when a conversation is taken up again with `--continue`.

`src/cellsource.almd` writes the program, `src/cell.almd` runs it, and `ci/cells-check.sh`
checks both through a conversation.
