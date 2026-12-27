# The versions this is built from

Awamoride moves to a newer one on purpose, at the end of a step, and not when it appears:
Almide's language and standard library still change in ways that break programs.

| part | version | commit |
|---|---|---|
| [Almide](https://github.com/almide/almide) | 0.71.3 | `1d9ad4a030d9fbf73907d9acfbdeb44ba8b99bd2` |
| [almai](https://github.com/almide-ai/almai) | 0.6.0 | `16c3a31b6b8fe8ccae8d11dba7e6e9c69b7bd526` |
| [golemide](https://github.com/O6lvl4/golemide) | 0.4.1 | `570314efb81771bc91917f2b22761c6caa80bba5` |
| [comide](https://github.com/O6lvl4/comide), where this started | 0.9.12 | `d0c8896a561b4804e8a146b85df8ce884ed1f082` |

almai is held by `almide.lock`. `almide.toml` refuses an Almide older than the one above but
not a newer one, and nothing holds golemide, which is a program of its own on `PATH`: for
those two this table is the record.

To install that Almide: `sh install.sh v0.71.3` with its `tools/install.sh`. To move a
version: change it here and in `almide.toml` or `almide.lock`, build, and run `ci/check.sh`
with golemide on `PATH`.
