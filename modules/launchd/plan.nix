{
  lib,
  pkgs,
  agents,
  daemons,
  agentUsers,
  loginUser,
}:
let
  plist = pkgs.formats.plist { };
  collect =
    kind: entries:
    lib.attrsets.mapAttrsToList (
      name: value:
      let
        original = value.config // value.extra.config;
        arguments = if original.ProgramArguments == null then [ ] else original.ProgramArguments;
        command =
          if (original.Program or null) != null then
            [ original.Program ] ++ lib.lists.drop 1 arguments
          else
            arguments;
        # launchd resolves bare executables through _PATH_STDPATH, independently
        # of the job environment. Use Bash explicitly because /bin/sh may
        # select Dash, whose exec has no -a support
        # Keep original arguments in the plist so launchd expands globs before
        # the runner consumes argv[0]. Program stays literal inside the runner
        resolveProgram = ''
          if ! program=$(PATH=/usr/bin:/bin:/usr/sbin:/sbin type -P -- "$program"); then
            printf >&2 'error: cannot find %s on the standard system path\n' "$argv0"
            exit 127
          fi
        '';
        runner = pkgs.writeText "launchd-exec" ''
          ${
            if arguments != [ ] then
              ''
                argv0=$1
                shift
              ''
            else
              "argv0=${lib.strings.escapeShellArg original.Program}"
          }
          ${
            if original.Program != null then
              "program=${lib.strings.escapeShellArg original.Program}"
            else
              ''
                program=$argv0
                ${
                  if original.EnableGlobbing == true then
                    ''
                      if [[ $program != */* ]]; then
                        ${resolveProgram}
                      fi
                    ''
                  else
                    lib.strings.optionalString (
                      arguments != [ ] && !lib.strings.hasInfix "/" (lib.lists.head arguments)
                    ) resolveProgram
                }
              ''
          }
          exec -a "$argv0" -- "$program" "$@"
        '';
        invocation = [
          "/bin/bash"
          "-p"
          (lib.toString runner)
        ];
        launcher = value.launcher.name;
        executable = if launcher == null then name else launcher;
        wrapper = pkgs.writeTextFile {
          name = "launcher";
          destination = "/bin/${executable}";
          executable = true;
          text = ''
            #!${value.launcher.shell}
            exec ${lib.strings.escapeShellArgs invocation} "$@"
          '';
        };
        definition =
          if !value.launcher.enable then
            original
          else
            lib.attrsets.removeAttrs original [
              "Program"
              "ProgramArguments"
            ]
            // {
              ProgramArguments =
                if value.wait.for.store then
                  [
                    "/bin/sh"
                    "-c"
                    ''/bin/wait4path /nix/store && exec "$@"''
                    "launchd"
                  ]
                  ++ invocation
                  ++ arguments
                else
                  [ "${wrapper}/bin/${executable}" ] ++ arguments;
            };
      in
      {
        inherit kind;
        users =
          if kind == "daemons" then [ "" ] else lib.lists.unique (agentUsers.${name} or [ loginUser ]);
        known = value.known.sources;
        restore = if value.on.remove.restore == null then null else "${value.on.remove.restore}";
        disabled = original.Disabled == true;
        load = value.load.on.activation && original.Disabled != true;
        domain = if kind == "daemons" then "system" else value.domain;
        label = original.Label;
        source = plist.generate "job.plist" definition;
        valid =
          command != [ ]
          && lib.lists.head command != ""
          && (original.Program == null || lib.strings.hasPrefix "/" original.Program)
          && original.Label != ""
          && !lib.strings.hasInfix "/" original.Label
          && lib.darwin.paths.isFileName executable
          && (value.script == "" || original.Program == null)
          # Early boot jobs cannot depend on the store-backed script runner
          && (value.launcher.enable || (!value.wait.for.store && value.script == "" && value.path == [ ]));
      }
    ) entries;
  # Store each plist once, but track installation and removal per account
  definitions = collect "daemons" daemons ++ collect "agents" agents;
  jobs = lib.lists.concatMap (
    item:
    lib.lists.map (user: lib.attrsets.removeAttrs item [ "users" ] // { inherit user; }) item.users
  ) definitions;
in
{
  inherit definitions jobs;
  manifest = lib.lists.map (
    item:
    lib.attrsets.removeAttrs item [
      "valid"
      "load"
      "known"
    ]
  ) jobs;
}
