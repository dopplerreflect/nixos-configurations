# Secrets

Secrets are encrypted with [agenix](https://github.com/ryantm/agenix). Only the
ciphertext is in the repo; the plaintext lives in `/run/agenix/` at runtime.
Each file is encrypted to two recipients: this host's SSH key
(`/etc/ssh/ssh_host_ed25519_key`) and the user's age key
(`~/.config/sops/age/keys.txt`).

| Item | Path |
| --- | --- |
| Recipients | `agenix-rules.nix` (repo root) |
| Ciphertext | `secrets/<name>.age` |
| Plaintext at runtime | `/run/agenix/<name>` |

`hosts/thinkpad/default.nix` has one `age.secrets.<name>` block per file, which
sets the path, the owner and the mode. The plugins that use a secret read it from
`/run/agenix/` per request, so the plaintext never reaches the nix store.

Run `agenix` from the repo root. It matches the name you type against the names
in `agenix-rules.nix`, so a path typed from another directory, or an absolute
path, does not match.

## Add a secret

1. Add the name to `agenix-rules.nix` in the repo root. The name is the path
   relative to that directory, so it keeps the `secrets/` prefix:

   ```nix
   "secrets/new-thing.age".publicKeys = [ host user ];
   ```

2. Create the file. agenix opens `$EDITOR`; type the value, save, exit.

   ```sh
   agenix -e secrets/new-thing.age -i /home/doppler/.config/sops/age/keys.txt
   ```

   To skip the editor, pipe the value in:

   ```sh
   printf 'my-secret-value\n' | agenix -e secrets/new-thing.age -i /home/doppler/.config/sops/age/keys.txt
   ```

   This creates `secrets/new-thing.age` with mode `0600`. Commit the `.age` file
   and never the plaintext.

3. Declare it in the `age` attribute of `hosts/thinkpad/default.nix`:

   ```nix
   secrets.new-thing = {
     file = ../../secrets/new-thing.age;
     owner = "doppler";
     mode = "0400";
   };
   ```

4. Build and test. Do not use `switch`: it changes the running system and the
   boot default.

   ```sh
   nh os build
   nh os test
   ```

   Evaluation fails until `secrets/new-thing.age` exists, because the flake
   references the file.

5. After activation, read the plaintext as yourself:

   ```sh
   cat /run/agenix/new-thing
   ```

## Read a secret

`age` needs only the identity, not the rules file:

```sh
nix shell nixpkgs#age -c age -d \
  -i /home/doppler/.config/sops/age/keys.txt secrets/ecowitt-credentials.age
```

`agenix -d secrets/ecowitt-credentials.age -i /home/doppler/.config/sops/age/keys.txt`
also works, but agenix 0.18.0 stops with `agenix needs a rules file` when it
cannot find one, so it only works while you are in the repo root. Use
`AGENIX_RULES=/path/to/agenix-rules.nix` to point at a rules file elsewhere.

## Rotate a secret

`agenix -e` decrypts the file into `$EDITOR` and encrypts it again with the
recipients from `agenix-rules.nix`:

```sh
agenix -e secrets/ecowitt-credentials.age -i /home/doppler/.config/sops/age/keys.txt
nh os test
```

To re-encrypt every secret to the current recipients, for example after you add
a recipient:

```sh
agenix -r -i /home/doppler/.config/sops/age/keys.txt
```

The EcowittStation plugin's own README
(`../home/dms/plugins/EcowittStation/README.md`) shows the format of the secret
in use.
