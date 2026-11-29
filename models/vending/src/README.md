# Vending machine sources

- `StM_VendingMachine_1/2/3.fbx`: the user's supplied models (FBX_VendingMachines.7z, 29 Nov 2026).
- The pack's own textures are NOT here: they are photographs of real machines carrying real drink brands,
  ads and a real person's face, which the game does not use.
- `clean/vm<n>_clean.png`: the pack's 256 px white texture with every photographed area painted out to
  bare panel. tools/bake_vending.gd tints these and paints invented displays and posters back in.

Godot does not import this folder (.gdignore). Rebake: `godot --headless --path . -s res://tools/bake_vending.gd`
(it warns that the FBX files' own textures are missing; that is expected).
