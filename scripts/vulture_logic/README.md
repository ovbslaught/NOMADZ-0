# vulture_logic — own NOMADZ code, 2026-12-10
Clean implementation, no external code copied (see lane AUDIT.md for patterns surveyed).
- `VultureHealth` + `VultureDamage`: hp/i-frames/signals, one damage door.
- `VultureArmCannon` (+`VultureProjectile`): manifests only while charging, 4 charge levels.
- `VultureProtonBlade`: visible/active only in swing window, arc+reach, once per swing. Targets: group `damageable`.
- `VultureCryptidBrain`: idle/patrol/stalk/chase/attack/flee/dead + steering.
- `VultureAnimState`: speed/ground -> idle/walk/run/jump/fall/attack/dead, AnimationTree travel if present.
Wire-up (controller lane, not done here): add nodes under player, call begin_charge/release/swing from input, put enemies in `damageable` with a VultureHealth child.
