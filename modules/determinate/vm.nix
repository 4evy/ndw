{
  config,
  lib,
  pkgs,
  determinate,
  ...
}:
let
  inherit (import ./paths.nix { inherit lib; }) runtimePath checkDirectory;
  cfg = config.determinateNix;
  vm = cfg.nixosVmBasedLinuxBuilder;
  upstream =
    (determinate.darwinModules.default { inherit config lib pkgs; })
    .options.determinateNix.nixosVmBasedLinuxBuilder;
  guest = vm.package.nixosConfig;
  # Resolve the system /var symlink before checking the state directory
  directory =
    if lib.strings.hasPrefix "/var/" vm.workingDirectory then
      "/private${vm.workingDirectory}"
    else
      vm.workingDirectory;
  hostKey = guest.environment.etc."ssh/ssh_host_ed25519_key.pub".source;
  knownHosts = pkgs.runCommand "builder-known-hosts" { } ''
    printf '%s ' ${lib.strings.escapeShellArg vm.hostName} > "$out"
    cat ${hostKey} >> "$out"
  '';
in
{
  # Share the Darwin module’s package override and guest-derived defaults
  options.determinateNix.nixosVmBasedLinuxBuilder = upstream // {
    hostName = upstream.hostName // {
      type = lib.types.strMatching "[a-zA-Z0-9][a-zA-Z0-9._-]*";
    };
    workingDirectory = upstream.workingDirectory // {
      type = lib.types.addCheck runtimePath (path: lib.strings.match "/[a-zA-Z0-9._+/-]+" path != null);
      description = "Dedicated root-owned directory for the macOS builder VM and its SSH identity.";
    };
    ephemeral = upstream.ephemeral // {
      description = ''
        Start each VM in a fresh temporary directory. Persistent disks in
        the working directory stay intact. Use relative disk image paths.
      '';
    };
  };

  config = lib.modules.mkIf vm.enable {
    assertions = [
      {
        assertion = cfg.enable && cfg.distributedBuilds && cfg.determinateNixd.builder.state == "disabled";
        message = "The NixOS VM requires Determinate Nix and distributed builds with the native builder disabled";
      }
    ];
    determinateNix = {
      distributedBuilds = true;
      determinateNixd.builder.state = "disabled";
      customSettings.builders-use-substitutes = lib.modules.mkDefault true;
      buildMachines = [
        {
          inherit (vm)
            hostName
            mandatoryFeatures
            maxJobs
            protocol
            speedFactor
            supportedFeatures
            systems
            ;
          sshUser = "builder";
        }
      ];
    };

    environment.files."ssh/ssh_config.d/100-${vm.hostName}.conf".text = ''
      Host ${vm.hostName}
        HostName 127.0.0.1
        HostKeyAlias ${vm.hostName}
        Port ${lib.toString guest.virtualisation.darwin-builder.hostPort}
        User builder
        IdentityFile ${directory}/keys/builder_ed25519
        IdentitiesOnly yes
        UserKnownHostsFile ${knownHosts}
        StrictHostKeyChecking yes
    '';

    system.activation.steps.determinate = {
      checks = checkDirectory "${directory}/keys";
      text = ''
        if [[ ! -d ${lib.strings.escapeShellArg directory} ]]; then
          install --directory --mode=700 -- ${lib.strings.escapeShellArg directory}
        fi
      '';
    };

    launchd.daemons.determinate-builder = {
      environment.NIX_SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
      script = ''
        umask 077
        export KEYS="$PWD/keys"
        # run-builder stages only the public key for the guest. Keep the
        # identity here instead of replacing /etc/nix/builder_ed25519
        mkdir -p -- "$KEYS"
        if [[ -L $KEYS || -L $KEYS/builder_ed25519 || -L $KEYS/builder_ed25519.pub ]]; then
          ${lib.darwin.shell.fail "Builder identity files and directory must not be symlinks"}
        fi
        if [[ ! -e $KEYS/builder_ed25519 && ! -e $KEYS/builder_ed25519.pub ]]; then
          /usr/bin/ssh-keygen -q -t ed25519 -N "" -f "$KEYS/builder_ed25519"
        fi
        ${lib.darwin.shell.failIf "[[ ! -f $KEYS/builder_ed25519 || ! -f $KEYS/builder_ed25519.pub ]]" "Incomplete SSH key pair in the VM working directory"}

        # macOS periodically removes old files under /tmp, including VM certs
        TMPDIR=$(mktemp -d "$PWD/.vm.XXXXXXXX")
        export TMPDIR USE_TMPDIR=1
        trap 'rm -rf -- "$TMPDIR"' EXIT
        ${lib.strings.optionalString vm.ephemeral ''cd "$TMPDIR"''}
        ${lib.meta.getExe' vm.package.run-builder "run-builder"}
      '';
      config = {
        KeepAlive = true;
        RunAtLoad = true;
        WorkingDirectory = directory;
        StandardErrorPath = "/var/log/determinate-builder.log";
        StandardOutPath = "/var/log/determinate-builder.log";
      };
    };
  };
}
