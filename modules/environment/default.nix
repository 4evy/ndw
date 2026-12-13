{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib.darwin.options) mkDefaultOption;
  cfg = config.environment;
  shell = lib.darwin.shell;
  shellPath =
    value:
    if lib.types.shellPackage.check value then
      "/run/current-system/sw${value.shellPath}"
    else
      toString value;
  loginShell = lib.types.addCheck (lib.types.either lib.types.shellPackage lib.types.path) (
    value:
    (!lib.attrsets.isDerivation value || lib.types.shellPackage.check value)
    && lib.strings.match "/[^[:space:][:cntrl:]#]+" (shellPath value) != null
  );
  sessionFor =
    variables:
    let
      state = values: lib.attrsets.filterAttrs (name: _: name == "XDG_STATE_HOME") values;
    in
    pkgs.writeText "session" (
      # Apply shell overrides before expanding profile-dependent values, while
      # other shell variables can still extend the shared environment
      shell.exportAll (state cfg.variables)
      + "\n"
      + shell.exportAll (state variables)
      + "\n"
      + shell.exportAll (lib.attrsets.removeAttrs cfg.variables [ "XDG_STATE_HOME" ])
      + "\n"
      + shell.exportAll (lib.attrsets.removeAttrs variables [ "XDG_STATE_HOME" ])
    );
in
{
  options.environment = {
    system.packages =
      mkDefaultOption (lib.types.listOf lib.types.package) [ ]
        "Packages to install for all users.";
    paths.link =
      mkDefaultOption (lib.types.listOf lib.types.str) [ ]
        "Package directories to link into the system profile.";
    outputs.install =
      mkDefaultOption (lib.types.listOf lib.types.str) [ ]
        "Extra package outputs to include in the system profile.";
    profiles =
      mkDefaultOption (lib.types.listOf lib.types.str) [ ]
        "Profiles in `PATH` order, with shell variables expanded at startup.";
    variables =
      mkDefaultOption lib.darwin.types.shellVariables { }
        "Environment variables to export in Bash and Zsh.";
    shell.aliases =
      mkDefaultOption (lib.types.attrsOf lib.types.str) { }
        "Command aliases for both Bash and Zsh.";
    shellInit =
      mkDefaultOption lib.types.lines ""
        "Commands to run after session variables, even in noninteractive shells.";
    loginShellInit =
      mkDefaultOption lib.types.lines ""
        "Shared login commands before shell-specific profile commands.";
    interactiveShellInit =
      mkDefaultOption lib.types.lines ""
        "Shared interactive commands before each shell’s `interactiveShellInit`.";
    shells =
      mkDefaultOption (lib.types.listOf loginShell) [ ] ''
        Login shells to register in `/etc/shells`. Shell packages are installed
        in the system profile. Use absolute paths for externally managed shells.
      ''
      // {
        example = lib.options.literalExpression ''[ pkgs.zsh "/opt/homebrew/bin/bash" ]'';
      };
  };
  config = {
    # Use definitions so modules can add paths without dropping the core ones
    environment.paths.link = [
      "/bin"
      "/etc/bash_completion.d"
      "/etc/xdg"
      "/share/man"
      "/share/terminfo"
      "/share/applications"
      "/share/icons"
      "/share/locale"
      "/share/zsh"
      "/share/bash-completion"
    ];
    environment.outputs.install = [ "man" ];
    environment.profiles = lib.modules.mkMerge [
      (lib.modules.mkOrder 800 [
        "$HOME/.nix-profile"
        "\${XDG_STATE_HOME:-$HOME/.local/state}/nix/profile"
      ])
      [
        "/run/current-system/sw"
        "/nix/var/nix/profiles/default"
      ]
    ];
    environment.variables = lib.attrsets.mapAttrs (_: lib.modules.mkDefault) {
      PATH = lib.strings.makeBinPath cfg.profiles + ":/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin";
      NIX_PROFILES = lib.strings.concatStringsSep " " (lib.lists.reverseList cfg.profiles);
      XDG_DATA_DIRS = lib.strings.concatMapStringsSep ":" (path: "${path}/share") cfg.profiles;
      XDG_CONFIG_DIRS = lib.strings.concatMapStringsSep ":" (path: "${path}/etc/xdg") cfg.profiles;
      TERMINFO_DIRS = lib.strings.concatStringsSep ":" (
        lib.lists.map (path: "${path}/share/terminfo") cfg.profiles ++ [ "/usr/share/terminfo" ]
      );
    };
    system.build.environment = pkgs.buildEnv {
      name = "environment";
      paths = cfg.system.packages;
      pathsToLink = cfg.paths.link;
      extraOutputsToInstall = cfg.outputs.install;
      ignoreCollisions = false;
      nativeBuildInputs = lib.attrsets.attrValues { inherit (pkgs) findutils; };
      postBuild = ''
        # Wrapped programs must be invoked through their public wrappers
        if [[ -d $out/bin ]]; then
          find "$out/bin" -maxdepth 1 -name '.*-wrapped' -type l -delete
        fi
      '';
    };
    system.build.session = sessionFor { };
    system.build.sessionFor = sessionFor;
    environment.system.packages = lib.lists.filter lib.types.shellPackage.check cfg.shells;
    environment.files.shells = lib.modules.mkIf (cfg.shells != [ ]) {
      known.macOS = true;
      text = lib.strings.concatLines (
        lib.lists.unique (
          [
            "/bin/bash"
            "/bin/csh"
            "/bin/dash"
            "/bin/ksh"
            "/bin/sh"
            "/bin/tcsh"
            "/bin/zsh"
          ]
          ++ lib.lists.map shellPath cfg.shells
        )
      );
      known.hashes = [
        # Apple's default /etc/shells
        "9d5aa72f807091b481820d12e693093293ba33c73854909ad7b0fb192c2db193"
      ];
    };
  };
}
