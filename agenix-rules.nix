# Recipients for the secrets in secrets/. agenix reads this file when you run it
# from the repo root, for `-e` (edit), `-d` (decrypt) and `-r` (rekey). The name
# agenix-rules.nix avoids the deprecation warning that secrets.nix prints in
# agenix 0.18.0.
# The names below are paths relative to this file, so they keep the secrets/
# prefix. Only public keys belong here, so this file is safe to commit.
let
  # This host, from /etc/ssh/ssh_host_ed25519_key.
  host = "age189c6t39enexzc0wdl0cnwctcx60xhw5ntyjlhf5mrnmdsqqyzvrq6yu86c";
  # The user, from ~/.config/sops/age/keys.txt.
  user = "age1d7cxya9wxd042c2waxlmu7cwg7yjacwkmjpgte0a47lkcmn0yszsjz3anx";
in
{
  "secrets/windy-api-key.age".publicKeys = [ host user ];
  "secrets/ecowitt-credentials.age".publicKeys = [ host user ];
}
