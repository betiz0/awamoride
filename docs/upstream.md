# Where this came from

Awamoride starts from comide, https://github.com/O6lvl4/comide, at commit
`d0c8896a561b4804e8a146b85df8ce884ed1f082` (2026-12-24, 0.9.12).

All 147 commits of its `main` are in this repository's history, with their authors, dates
and messages. This repository names objects by SHA-256 and comide's by SHA-1, so the same
commit has a different id here, and a comide id quoted in an old message is comide's.
comide's branches and tags were not taken.

The two histories cannot be fetched into each other. To take a later change from comide,
carry it as a patch: `git format-patch -1 ID` in a clone of comide, `git am -3` here.
