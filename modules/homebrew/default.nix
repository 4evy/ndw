{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.homebrew;
  command = lib.strings.escapeShellArgs;
  brewfile = pkgs.writeText "Brewfile" cfg.brewfile;
  brew = "${cfg.prefix}/bin/brew";
in
{
  imports = [ ./options.nix ];
  config = lib.modules.mkMerge [
    {
      homebrew.brewfile = import ./brewfile.nix { inherit lib cfg; };
    }
    (lib.modules.mkIf cfg.enable {
      assertions = [
        {
          assertion = cfg.user != null && cfg.user != "root";
          message = "Set homebrew.user or system.primary.user to the non-root owner of Homebrew";
        }
      ];
      system.build.brewfile = brewfile;
      environment.variables = {
        HOMEBREW_BUNDLE_FILE = lib.modules.mkIf cfg.global.brewfile (lib.toString brewfile);
        HOMEBREW_NO_AUTO_UPDATE = lib.modules.mkIf (!cfg.global.auto.update) "1";
      };
      programs.bash.init.extra = lib.modules.mkIf cfg.bash.integration.enable (
        lib.modules.mkOrder 90 ''
          if [[ -x ${lib.strings.escapeShellArg brew} ]]; then
            eval "$(${
              command [
                brew
                "shellenv"
                "bash"
              ]
            })"
            if [[ -r ${lib.strings.escapeShellArg "${cfg.prefix}/etc/profile.d/bash_completion.sh"} ]]; then
              source ${lib.strings.escapeShellArg "${cfg.prefix}/etc/profile.d/bash_completion.sh"}
            else
              for completion in ${lib.strings.escapeShellArg "${cfg.prefix}/etc/bash_completion.d/"}*; do
                if [[ -r $completion ]]; then
                  source "$completion";
                fi
              done
              unset completion
            fi
          fi
        ''
      );
      programs.zsh.init.content = lib.modules.mkIf cfg.zsh.integration.enable (
        lib.modules.mkOrder 515 ''
          if [[ -x ${lib.strings.escapeShellArg brew} ]]; then
            eval "$(${
              command [
                brew
                "shellenv"
                "zsh"
              ]
            })"
          fi
        ''
      );
      system.activation.steps = import ./activation.nix {
        inherit
          lib
          pkgs
          cfg
          brew
          brewfile
          ;
      };
    })
  ];
}
