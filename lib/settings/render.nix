{ lib, live }:
let
  q = lib.strings.escapeShellArg;
  inherit (import ./plist.nix { inherit lib; }) xml document;

  checkDomain = import ../defaults/domain.nix { inherit lib; };
  domain =
    key:
    if key.scope == "system" then
      q (
        if lib.strings.hasPrefix "/" key.domain then key.domain else "/Library/Preferences/${key.domain}"
      )
    else if lib.strings.hasPrefix "~/" key.domain then
      ''"$HOME"/${q (lib.strings.removePrefix "~/" key.domain)}''
    else
      q (checkDomain key.domain);

  defaultsFor =
    verb: key: rest:
    lib.lists.optional key.byHost "-currentHost"
    ++ [
      verb
      (domain key)
    ]
    ++ lib.lists.map q (lib.lists.optional (key.name != null) key.name ++ rest);

  # defaults interprets some dictionary keys as type flags. Serialize
  # complete values as XML, including floats that -float would round
  writeValues =
    type: value:
    if type == null || type == "dict" || type == "array" then
      [ (document value) ]
    else if type == "float" then
      let
        number = if lib.trivial.isFloat value then lib.strings.toJSON value else lib.toString value;
      in
      [ "<real>${lib.strings.escapeXML number}</real>" ]
    else if type == "array-add" then
      [ "-array-add" ] ++ lib.lists.map xml value
    else if type == "dict-add" then
      [ "-dict-add" ]
      ++ lib.lists.concatLists (
        lib.attrsets.mapAttrsToList (k: v: [
          k
          (xml v)
        ]) value
      )
    else
      [
        "-${type}"
        (if lib.trivial.isBool value then lib.trivial.boolToString value else lib.toString value)
      ];

  defaults = args: "/usr/bin/defaults ${lib.strings.concatStringsSep " " args}";

  # Propagate failures so activation cannot commit a partially applied system
  orReport =
    operation: command:
    "${command} || { printf '%s\\n' ${q "darwin.settings: ${operation.op} failed for ${operation.key.domain}.${lib.toString operation.key.name}"} >&2; exit 1; }";

  step =
    s:
    if s.op == "write" then
      orReport s (defaults (defaultsFor "write" s.key (writeValues s.key.type s.value)))

    else if s.op == "delete" then
      "${defaults (defaultsFor "delete" s.key [ ])} 2>/dev/null || true"

    else if s.op == "writeFlags" then
      let
        read = defaults (defaultsFor "read" s.key [ ]);
        write = defaults (defaultsFor "write" s.key [ "-int" ]);
      in
      ''
        current=$(${read} 2>/dev/null || echo ${lib.toString s.absent})
        if [[ $current =~ ^-?[0-9]+$ ]]; then
          # Leading zeroes must not select Bash's octal arithmetic base
          if [[ $current == -* ]]; then
            current=$((-10#''${current#-}))
          else
            current=$((10#$current))
          fi
        else
          current=0
        fi
        ${orReport s "${write} \"$(( (current & ~${lib.toString s.mask}) | ${lib.toString s.bits} ))\""}''

    else if s.op == "mergeDict" then
      if
        lib.lists.any lib.attrsets.isAttrs (lib.attrsets.attrValues s.entries)
        || lib.lists.any (lib.strings.hasPrefix "-") (lib.attrsets.attrNames s.entries)
      then
        if s.key.scope != "user" || s.key.byHost || lib.strings.hasPrefix "~/" s.key.domain then
          throw "Nested or flag-like dictionary keys require a plain user preference domain"
        else
          orReport s (live.mergeDict s.key.domain s.key.name s.entries)
      else
        orReport s (defaults (defaultsFor "write" s.key (writeValues "dict-add" s.entries)))

    # defaults can't edit an array in place
    else if s.op == "setMembers" then
      if s.key.byHost || s.key.scope != "user" || lib.strings.hasPrefix "~/" s.key.domain then
        throw "setMembers only supports plain user domains, not ${s.key.domain}"
      else
        orReport s (live.setMembers s.key.domain s.key.name s.members)

    else if s.op == "restore" then
      let
        file = q s.file;
        write = defaults (defaultsFor "write" s.key [ ]);
        delete = defaults (defaultsFor "delete" s.key [ ]);
        path = lib.strings.replaceStrings [ "." ] [ "\\." ] s.key.name;
      in
      # Validate before touching preferences. A single write also avoids
      # losing the original domain if the new value exceeds the argv limit
      orReport s (
        if s.key.name == null then
          ''
            ( snapshot=$(/usr/bin/plutil -convert xml1 -o - -- ${file}) &&
              ${write} "$snapshot" )''
        else
          ''
            (
              if snapshot=$(/usr/bin/plutil -extract ${q path} xml1 -o - -- ${file} 2>/dev/null); then
                ${write} "$snapshot"
              elif [[ $(/usr/bin/plutil -convert json -o - -- ${file}) == '{}' ]]; then
                # Capture uses an empty dictionary for an absent preference
                ${delete} 2>/dev/null || true
              else
                exit 1
              fi
            )''
      )

    else if s.op == "run" then
      s.command

    else
      throw "unknown plan step ${s.op}";

in
{
  /**
    Generate a command exporting a key's whole preference domain to a file

    Ignore the key name. `file` is inserted as shell source so callers can use
    runtime variables. Quote literal paths with `lib.strings.escapeShellArg`

    # Inputs

    `key`
    : Storage key identifying the domain and scope

    `file`
    : Trusted shell expression for the destination

    # Type

    ```
    export :: StorageKey -> String -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.render.export` usage example

    ```nix
    s.render.export (s.user "com.apple.dock" "autohide") "\"$dir\"/dock.plist"
    ```

    :::
  */
  export = key: file: "${defaults (defaultsFor "export" (key // { name = null; }) [ ])} ${file}";

  /**
    Render an operation plan as Bash source without executing it

    Render storage edits and `run` commands in plan order, then unique
    notifications, process restarts, and `afterwards` commands. Deduplicate
    restarts by process name. Any discard request makes that process use SIGKILL

    Write failures exit with status 1. Deletes, notifications, and restarts
    ignore failures. Nested dictionary merges and array membership edits require
    plain user preference domains. Restores replace only the named key or the
    whole domain if the name is null

    The output has no shebang. Run it with Bash and failure handling such as
    `bash -e`, in the appropriate user or root context

    # Inputs

    `plan`
    : List of operation records from `ops`

    # Type

    ```
    script :: Plan -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.render.script` usage example

    ```nix
    s.render.script [ (s.ops.write (s.user "com.apple.dock" "autohide") true) ]
    ```

    :::
  */
  script =
    plan:
    let
      ofOp = op: lib.lists.filter (s: s.op == op) plan;
      restarts = ofOp "restart";
      discarded = process: lib.lists.any (s: s.process == process && s.discard) restarts;
    in
    lib.strings.concatStringsSep "\n" (
      lib.lists.map step (
        lib.lists.filter (
          s:
          !(lib.lists.elem s.op [
            "notify"
            "restart"
            "afterwards"
          ])
        ) plan
      )
      ++ lib.lists.map (name: "/usr/bin/notifyutil -p ${q name} 2>/dev/null || true") (
        lib.lists.unique (lib.lists.map (s: s.name) (ofOp "notify"))
      )
      ++ lib.lists.map (
        process:
        "/usr/bin/killall ${lib.strings.optionalString (discarded process) "-KILL "}-- ${q process} 2>/dev/null || true"
      ) (lib.lists.unique (lib.lists.map (s: s.process) restarts))
      ++ lib.lists.unique (lib.lists.map (s: s.command) (ofOp "afterwards"))
    );
}
