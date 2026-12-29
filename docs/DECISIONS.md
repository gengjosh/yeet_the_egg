# Decisions made without asking (night of 2026-12-28)

- **Rare creatures are 6.5-9 studs tall (were 8-15).** Ten of them fill a pen without piling up; at 7-10 they still overlapped in 22% of pairs. Undo in `GameConfig.Heights`.
- **Mutations keep dark, middle and light tones** (`DRESSES` in `PetFactory.luau`) so the new models' detail stays visible.
- **Backups** of the place file go in `backups/`, named after their commit. Git ignores that folder.
