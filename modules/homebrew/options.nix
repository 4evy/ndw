{ config, lib, ... }:
let
  inherit (lib.darwin.options) mkDefaultOption;
  cfg = config.homebrew;
  nullable = lib.darwin.options.mkNullableOption;
  strings = mkDefaultOption (lib.types.listOf lib.types.str) [ ];
  caskArgs = lib.types.attrsOf (lib.types.nullOr (lib.types.either lib.types.str lib.types.bool));
  entries =
    options: description:
    lib.options.mkOption {
      type = lib.types.listOf (
        lib.types.coercedTo lib.types.str (name: { inherit name; }) (
          lib.types.submodule {
            options = {
              name = lib.options.mkOption {
                type = lib.types.nonEmptyStr;
                description = "Name of the Brewfile entry.";
              };
            }
            // options;
          }
        )
      );
      default = [ ];
      inherit description;
    };
  trusted =
    default: mkDefaultOption lib.types.bool default "Trust this entry when its name includes the tap.";
  tapTrust = lib.types.submodule {
    options =
      lib.attrsets.genAttrs
        [
          "formula"
          "formulae"
          "cask"
          "casks"
          "command"
          "commands"
        ]
        (
          name:
          nullable (lib.types.either lib.types.str (lib.types.listOf lib.types.str)) "Names of ${name} to trust within this tap."
        );
  };
  postinstall = nullable lib.types.str "Shell command to run after each install or upgrade.";
in
{
  options.homebrew = {
    enable = lib.options.mkEnableOption "Homebrew Bundle for an existing Homebrew installation";
    user =
      mkDefaultOption (lib.types.nullOr lib.darwin.types.accountName) config.system.primary.user
        "Non-root account that owns Homebrew."
      // {
        defaultText = lib.options.literalExpression "config.system.primary.user";
      };
    prefix = mkDefaultOption (lib.types.addCheck lib.types.str (
      value: lib.strings.hasPrefix "/" value
    )) "/opt/homebrew" "Homebrew installation directory from `brew --prefix`.";
    bash.integration.enable = lib.options.mkEnableOption "the Homebrew environment and completions in Bash";
    zsh.integration.enable = lib.options.mkEnableOption "the Homebrew environment and completions in Zsh";
    on.activation = {
      cleanup =
        mkDefaultOption (lib.types.coercedTo lib.types.str (mode: { inherit mode; }) (
          lib.types.submodule {
            options = {
              mode =
                mkDefaultOption
                  (lib.types.enum [
                    "none"
                    "check"
                    "uninstall"
                    "zap"
                  ])
                  "none"
                  ''
                    Action for unlisted packages.

                    `zap` can also delete user data.
                  '';
              types =
                mkDefaultOption
                  (lib.types.addCheck (lib.types.listOf (
                    lib.types.enum [
                      "formula"
                      "cask"
                      "tap"
                      "mas"
                      "vscode"
                      "go"
                      "cargo"
                      "uv"
                      "npm"
                      "krew"
                    ]
                  )) (values: values != [ ]))
                  [
                    "formula"
                    "cask"
                    "tap"
                  ]
                  "Package types to check or remove, including manually installed packages.";
            };
          }
        )) { } "How to handle unlisted packages, as a mode or a set of cleanup options."
        // {
          example = {
            mode = "uninstall";
            types = [
              "formula"
              "cask"
              "tap"
              "vscode"
            ];
          };
        };
      auto.update = mkDefaultOption lib.types.bool false "Refresh Homebrew metadata during activation.";
      upgrade = mkDefaultOption lib.types.bool false "Upgrade installed packages during activation.";
      extra.env = mkDefaultOption (lib.types.addCheck (lib.types.attrsOf lib.types.str) (
        values: lib.lists.all lib.strings.isValidPosixName (lib.attrsets.attrNames values)
      )) { } "Environment variables for Homebrew checks and installation.";
      extra.flags =
        mkDefaultOption (lib.types.listOf (
          lib.types.enum [
            "--debug"
            "-d"
            "--force"
            "-f"
            "--quiet"
            "-q"
            "--verbose"
            "-v"
          ]
        )) [ ] "Force and logging flags for `brew bundle install`, one per entry."
        // {
          example = [ "--verbose" ];
        };
    };
    global = {
      brewfile =
        mkDefaultOption lib.types.bool false
          "Use ndw’s Brewfile for manual `brew bundle` commands.";
      auto.update =
        mkDefaultOption lib.types.bool true
          "Allow Homebrew to update itself in managed shells.";
    };
    taps = entries {
      clone_target = nullable lib.types.str "Git URL to clone in place of the default GitHub URL.";
      force_auto_update = nullable lib.types.bool "Request automatic updates for this non-GitHub tap.";
      trusted =
        mkDefaultOption (lib.types.either lib.types.bool tapTrust) false
          "Trust specific entries by name or the entire tap with `true`."
        // {
          example = {
            formulae = [ "tool" ];
            commands = [ "helper" ];
          };
        };
    } "Repositories to tap by name or Brewfile attributes.";
    cask.args = mkDefaultOption caskArgs { } "Installation options for all casks." // {
      apply = lib.attrsets.filterAttrs (_: value: value != null);
      example = {
        appdir = "~/Applications";
        require_sha = true;
      };
    };
    greedy.casks = nullable lib.types.bool "Include unversioned and self-updating casks in upgrades.";
    brews = entries {
      args = nullable (lib.types.listOf lib.types.str) "Installation flags without leading dashes.";
      conflicts_with = nullable (lib.types.listOf lib.types.str) "Formulae to stop and unlink before installation.";
      restart_service = nullable (lib.types.either lib.types.bool (
        lib.types.enum [
          "changed"
          "always"
        ]
      )) "Restart this formula’s service after installation.";
      start_service = nullable lib.types.bool "Start this formula’s service if it’s stopped.";
      link = nullable (lib.types.either lib.types.bool (
        lib.types.enum [ "overwrite" ]
      )) "Link this formula, optionally overwriting existing links.";
      inherit postinstall;
      version_file = nullable lib.types.str "File for the installed version, resolving relative paths from the owner’s home.";
      trusted = trusted true;
    } "Formulae to install by name or Brewfile attributes.";
    casks = entries {
      args = nullable caskArgs "Installation options for this cask.";
      greedy =
        mkDefaultOption (lib.types.nullOr lib.types.bool) cfg.greedy.casks
          "Include this unversioned or self-updating cask in upgrades."
        // {
          defaultText = lib.options.literalExpression "config.homebrew.greedy.casks";
        };
      inherit postinstall;
      trusted = trusted true;
    } "Casks to install by name or Brewfile attributes.";
    mas.apps =
      mkDefaultOption (lib.types.attrsOf lib.types.ints.positive) { }
        "Mac App Store IDs by app name for the signed-in Homebrew user.";
    vscode = strings "Extensions to install with a compatible VS Code editor.";
    go.packages = mkDefaultOption (lib.types.listOf (
      lib.types.addCheck lib.types.nonEmptyStr (name: !(lib.strings.hasInfix "@" name))
    )) [ ] "Go import paths without the `@latest` suffix Homebrew adds.";
    cargo.packages = entries {
      source = nullable lib.types.str ''
        Remote Git URL for `cargo install --git`, optionally with
        `?branch=`, `?tag=`, or `?rev=`.
      '';
    } "Cargo crates to install by name or Brewfile attributes.";
    uv.tools = entries {
      "with" = nullable (lib.types.listOf lib.types.str) "Extra requirements for this uv tool.";
      source = nullable lib.types.str "Remote requirement or Git URL for this uv tool.";
    } "uv tools to install by name or Brewfile attributes.";
    npm.packages = strings "npm packages to install globally.";
    krew.plugins = strings "`kubectl` plugins to install with Krew.";
    extra.config =
      mkDefaultOption lib.types.lines ""
        "Ruby to append to the Brewfile and run even during checks.";
    brewfile = lib.options.mkOption {
      type = lib.types.str;
      readOnly = true;
      internal = true;
      description = "Contents of the Brewfile at `system.build.brewfile`.";
    };
  };
}
