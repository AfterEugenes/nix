{ ... }:

{
  # `git push` to GitHub over SSH.
  #
  # ssh only offers default-named keys (id_ed25519, id_rsa, ...) by itself.
  # The GitHub key lives in ~/.ssh/id_ed25519_git, so without this block no
  # identity is offered and pushes fail with "Permission denied (publickey)".
  # The same mapping exists in ~/.ssh/config; this keeps it working across
  # rebuilds and machines managed by this flake. The path is absolute so it
  # also resolves when git/ssh runs through sudo (where ~ = /root).
  programs.ssh.hosts."github.com" = {
    order = 100;
    User = "git";
    IdentityFile = "/home/fihnn/.ssh/id_ed25519_git";
    IdentitiesOnly = true;
  };
}
