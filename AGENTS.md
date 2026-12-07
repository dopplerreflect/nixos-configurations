# SOURCE CONTROL
Use jj if you need to inspect anything in source control. Do not make commits without permission.

# CRITICAL
DO NOT EDIT ANY FILES WITHOUT PERMISSION.

You may inspect file content to help plan.
You may write files to /tmp when you need to test a solution.
Before changing anything in the working copy, explain your plan and ask for permission.

# SYSTEM REBUILDS
Never use `nixos-rebuild switch` or `nh os switch`; they change the running system and the boot default.
Use a build or test instead: `nixos-rebuild build` / `nixos-rebuild test`, or `nh os build` / `nh os test`.
Prefer a dry run first: `nixos-rebuild dry-build`, `nixos-rebuild dry-activate`, or `nh os build -n` / `nh os test -n` (`--dry`).
