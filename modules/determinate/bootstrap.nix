{
  lib,
  pkgs,
  cfg,
  runtime,
}:
let
  inherit (runtime)
    nixd
    bootstrapPath
    initArguments
    verifyNixd
    ;
  inherit (import ./paths.nix { inherit lib; }) checkDirectory;
  command = lib.strings.escapeShellArgs;
  failIf = lib.darwin.shell.failIf;
in
{
  determinate = {
    deps = [ "files" ];
    runtimeInputs = lib.attrsets.attrValues {
      inherit (cfg) package;
      inherit (pkgs) cctools;
    };
    checks = ''
      ${failIf "[[ ! -d /nix/var/nix/db || ! -f /etc/fstab ]]" "install Determinate Nix before setting determinateNix.enable"}
      ${failIf "! /usr/bin/grep -Eq '^[^#]+[[:space:]]/nix[[:space:]]+apfs[[:space:]]' /etc/fstab" "determinateNix requires an existing APFS Nix volume"}
      ${failIf "! /usr/bin/dscl /Local/Default -read /Groups/nixbld >/dev/null 2>&1" "determinateNix requires the installer's nixbld group"}
      ${failIf "[[ -e /Library/LaunchDaemons/org.nixos.nix-daemon.plist ]]" "remove the upstream Nix daemon before enabling Determinate runtime management"}
      ${failIf "/bin/launchctl print system/org.nixos.nix-daemon >/dev/null 2>&1" "unload the upstream Nix daemon before enabling Determinate runtime management"}
      ${failIf "[[ ! -L /nix/var/nix/daemon-socket/socket || $(readlink --canonicalize-missing -- /nix/var/nix/daemon-socket/socket) != $(readlink --canonicalize-missing -- /var/run/nix-daemon.socket) ]]" "the Nix daemon socket must point to /var/run/nix-daemon.socket"}
      # Isolate version discovery from a newer installed configuration
      # that the selected runtime might not understand on a downgrade
      determinate_version=$(NIX_CONF_DIR=/var/empty NIX_USER_CONF_FILES=/dev/null NIX_CONFIG="" ${
        command [
          "${cfg.package}/bin/nix"
          "--version"
        ]
      })
      ${failIf "[[ $determinate_version != *'(Determinate Nix '* ]]" "determinateNix.package must provide Determinate Nix"}
      ${lib.strings.concatMapStringsSep "\n"
        (
          name:
          failIf "[[ ! -x ${command [ "${cfg.package}/bin/${name}" ]} ]]" "determinateNix.package must provide ${name}"
        )
        [
          "nix-env"
          "nix-daemon"
          "nix-store"
        ]
      }
      ${verifyNixd} ${command [ nixd ]}
      # The early boot executable must not link against store libraries
      determinate_libraries=$(${lib.meta.getExe' pkgs.cctools "otool"} -L ${command [ nixd ]})
      ${failIf ''/usr/bin/tail -n +2 <<< "$determinate_libraries" | /usr/bin/grep -Ev "^[[:space:]]+(/usr/lib/|/System/Library/)"'' "Nixd must use only macOS libraries for early boot"}
      ${checkDirectory (lib.filesystem.dirOf bootstrapPath)}
      if [[ -e ${command [ bootstrapPath ]} || -L ${command [ bootstrapPath ]} ]]; then
        ${failIf "[[ -L ${command [ bootstrapPath ]} || ! -f ${command [ bootstrapPath ]} || ! -x ${command [ bootstrapPath ]} ]]" "Nixd bootstrap executable must be a regular executable"}
        determinate_owner=$(stat --format=%u -- ${command [ bootstrapPath ]})
        determinate_mode=$(stat --format=%a -- ${command [ bootstrapPath ]})
        ${failIf "[[ $determinate_owner != 0 ]] || (( 8#$determinate_mode & 0022 ))" "Nixd bootstrap executable must be root-owned and writable only by root"}
      fi
    '';
    text = ''
      # Stop installer repair before it can rewrite the selected services
      if /bin/launchctl print system/systems.determinate.nix-installer.nix-hook >/dev/null 2>&1; then
        launchd_bootout "" system/systems.determinate.nix-installer.nix-hook
      fi
      # Copy into a versioned, root-owned location before installing the
      # mount job. Old copies remain usable by previous generations
      install --directory --mode=755 -- ${command [ (lib.filesystem.dirOf bootstrapPath) ]}
      if ! cmp --silent -- ${
        command [
          nixd
          bootstrapPath
        ]
      }; then
        (
          determinate_copy=$(${
            command [
              "mktemp"
              "--tmpdir=${lib.filesystem.dirOf bootstrapPath}"
              ".nixd.XXXXXXXX"
            ]
          })
          trap 'rm --force -- "$determinate_copy"' EXIT
          install --mode=755 --no-target-directory -- \
            ${command [ nixd ]} "$determinate_copy"
          ${verifyNixd} "$determinate_copy"
          mv --force --no-copy --no-target-directory -- "$determinate_copy" ${command [ bootstrapPath ]}
        )
      fi
      ${command (
        initArguments
        ++ [
          "--stop-after"
          "nix-configuration"
        ]
      )}
    '';
  };
  launchd.deps = [ "determinate" ];
}
