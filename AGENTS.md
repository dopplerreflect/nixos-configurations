# SOURCE CONTROL
Use jj if you need to inspect anything in source control. Do not make commits without permission.

# CRITICAL
DO NOT EDIT ANY FILES WITHOUT PERMISSION.

# SYSTEM REBUILDS
Never use `nixos-rebuild switch` or `nh os switch`; they change the running system and the boot default.
Use a build or test instead: `nixos-rebuild build` / `nixos-rebuild test`, or `nh os build` / `nh os test`.
Prefer a dry run first: `nixos-rebuild dry-build`, `nixos-rebuild dry-activate`, or `nh os build -n` / `nh os test -n` (`--dry`).
