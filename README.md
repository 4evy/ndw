# ![Orange snowflake](.github/logo.svg) ndw

**[Read the docs](https://4evy.github.io/ndw/)** ·
[Options](https://4evy.github.io/ndw/options/) ·
[Settings catalog](https://4evy.github.io/ndw/catalog/) ·
[Migration](https://4evy.github.io/ndw/migration/)

Use ndw to manage packages, Homebrew, shells, and macOS preferences in one Nix
flake. This fork of nix-darwin targets Apple silicon Macs running macOS 27 or
later.

## Quick start

Install Nix with flakes enabled and use an account with `sudo` access. Save
this configuration as `flake.nix`, replacing `your-username` with the short
name from `id -un`.

```nix
{
  inputs.ndw.url = "github:4evy/ndw";

  outputs = inputs: {
    darwin.configurations.mac = inputs.ndw.lib.darwin.system {
      modules = [
        {
          system.primary.user = "your-username";
          programs.zsh.enable = true;
        }
      ];
    };
  };
}
```

From the flake directory, check the configuration for conflicts on your Mac.

```sh
nix run github:4evy/ndw -- check --flake .#mac
```

Once the checks pass, switch to the new generation.

```sh
nix run github:4evy/ndw -- switch --flake .#mac
```

Open a new shell to use the installed `darwin` command. After editing your
flake, run `darwin check --flake .#mac` and then `darwin switch --flake .#mac`.
If a change causes problems, you can
[reactivate an earlier generation](https://4evy.github.io/ndw/activation/#roll-back).
