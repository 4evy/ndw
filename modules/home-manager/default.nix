{
  config,
  lib,
  options,
  ...
}:
let
  cfg = config.home-manager;
  checkAccount =
    _: user:
    let
      inherit (user.home) username homeDirectory;
      uid = user.home.uid or null;
      account = lib.strings.escapeShellArg username;
      managed = lib.lists.elem username config.users.knownUsers;
    in
    ''
      (
        hm_uid=$(id --user -- ${account} 2>/dev/null) || hm_uid=
        if [[ -z $hm_uid ]]; then
          ${
            if managed then
              "exit 0"
            else
              lib.darwin.shell.fail "error: Home Manager account ${username} does not exist"
          }
        fi
        ${lib.strings.optionalString (uid != null) (
          lib.darwin.shell.failIf "[[ $hm_uid != ${lib.toString uid} ]]" "unexpected UID for Home Manager account ${username}"
        )}
        hm_home=$(users_home ${account})
        if [[ ! "$hm_home" -ef ${lib.strings.escapeShellArg homeDirectory} ]]; then
          printf >&2 'error: Home Manager expects %s for %s but macOS reports %s\n' \
            ${lib.strings.escapeShellArg homeDirectory} ${account} "$hm_home"
          exit 2
        fi
      )
    '';
  # Both launchd domains install into the same per-account plist directory
  agentConflicts =
    user:
    let
      installed = lib.attrsets.filterAttrs (
        name: agent:
        agent.enable
        && lib.lists.elem user.home.username (
          config.launchd.agentUsers.${name} or [ config.system.primary.user ]
        )
      ) config.launchd.agents;
      labels = lib.attrsets.mapAttrsToList (_: agent: lib.strings.toLower agent.config.Label) installed;
    in
    lib.attrsets.filterAttrs (
      _: agent: agent.enable && lib.lists.elem (lib.strings.toLower agent.config.Label) labels
    ) (user.launchd.agents or { });
in
{
  config = lib.attrsets.optionalAttrs (options ? home-manager.users) {
    # Match Home Manager's identity checks before any system changes
    system.activation.checks = lib.strings.concatMapAttrsStringSep "\n" checkAccount cfg.users;

    assertions = lib.lists.concatLists (
      lib.attrsets.mapAttrsToList (
        name: user:
        [
          {
            assertion = !(user.programs.zsh.enable or false);
            message = ''
              Set home-manager.users.${name}.programs.zsh.enable = false and move
              Zsh settings to ndw’s programs.zsh. Loading both sets of startup files
              can initialize completion and plugins twice or override shell settings.
            '';
          }
        ]
        ++ lib.attrsets.mapAttrsToList (key: agent: {
          assertion = false;
          message = ''
            home-manager.users.${name}.launchd.agents.${key} and ndw both install
            ${agent.config.Label}.plist for ${user.home.username}. Disable one agent
            or give it a different label.
          '';
        }) (agentConflicts user)
      ) cfg.users
    );

    # Home Manager's Nushell loader checks the nix-darwin session marker
    system.build.setEnvironment = config.system.build.session;
    environment.variables.__NIX_DARWIN_SET_ENVIRONMENT_DONE = lib.modules.mkIf (cfg.users != { }) (
      lib.modules.mkDefault "1"
    );

    # Home Manager normally loads these variables from its own .zshenv
    programs.zsh.env.extra = lib.modules.mkIf (config.programs.zsh.enable && cfg.users != { }) (
      lib.modules.mkBefore ''
        case "$USERNAME" in
          ${lib.strings.concatMapAttrsStringSep "\n" (_: user: ''
            ${lib.strings.escapeShellArg user.home.username})
              . "${user.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"
              ;;
          '') cfg.users}
        esac
      ''
    );

    # With per-user profiles, ndw installs the bundles from home.path
    home-manager.sharedModules = lib.lists.optional cfg.useUserPackages {
      targets.darwin = {
        copyApps.enable = lib.modules.mkDefault false;
        linkApps.enable = lib.modules.mkDefault false;
      };
    };
  };
}
