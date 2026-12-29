# Model style guide

Everything in the game is flat-shaded, chunky and angular, like toy bricks carved with an axe.

- Build with `sculpt.py`. A model file has `build()` returning a list of `Mesh`. See `chick.py`.
- Units are studs. +X points down the lane, +Y up, players stand at -X looking to +X. y=0 is the ground.
- No round shapes: rings have 5 to 8 sides with uneven radii, blocks have chamfered corners,
  long flat faces are broken by steps, bevels or facets. No plain slabs and no plain boxes.
- Exaggerate: thick, tapered, leaning. Big shapes first, then a few medium ones, very little small detail.
- 2 or 3 tones per main colour, as separate meshes, darker toward the bottom.
- One mesh per colour and moving part. Few meshes: each one is a draw call.
- Material "Stud" on everything, "Neon" only on accents that must draw the eye, "Gloss" for eyes only.
- Stud size is fixed by `STUD` in sculpt.py. Never change it.
- Bright saturated toy colours. Creatures and pads stand out most; scenery is simpler and calmer.
- Original designs only: no logos, characters or shapes copied from another game.
- Triangle limits: launch pad 8,000, training pad 5,000, tree or prop 1,500, landmark 10,000. Aim well under.
- Closed shapes with outward faces. Skip faces nobody can see (undersides on the ground).
