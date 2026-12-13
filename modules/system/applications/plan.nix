{ lib }:
{
  inventory = ''
    split("\u0000")[:-1] as $fields
    | [range(0; $fields | length; 3) as $i
       | {name: $fields[$i], kind: $fields[$i + 1], uid: ($fields[$i + 2] | tonumber)}]
  '';
  tasks = ''
    def resolve: map(.uid //= $uids[.user]);
    resolve as $current | ($previous | resolve) as $previous
    | ($current + $previous) | group_by([.user, .uid])
    | map(. as $history | $history[0] as $owner
      | ([$current[] | select(.user == $owner.user and .uid == $owner.uid)][0]) as $new
      | ($new // $owner) + {
          source: ($new.source // $empty), current: ($new != null),
          entries: ($new.entries // []),
          previous: [$previous[] | select(.user == $owner.user and .uid == $owner.uid)
                     | .entries[]] | unique_by([.name, .kind])
        }
      | select((.entries + .previous | length) > 0))
  '';
  ownerFields = {
    entry = "tojson";
    user = ".user";
    uid = ".uid | tostring";
    gid = ".gid | tostring";
    current = ".current | tostring";
    managed = ".managed // false | tostring";
    create_home = ".createHome // false | tostring";
    home = ''.home // ""'';
    empty = "(.entries | length == 0) | tostring";
  };
  reconcile = ''
    . + {target: $target, gid: $gid}
    | . as $task | INDEX($existing[]; .name) as $installed
    | INDEX($task.previous[]; .name) as $owned
    | [$task.entries[] as $entry | $installed[$entry.name] as $live
       | select($live != null and ($live.kind == "l" or $live.kind != $entry.kind
           or $live.uid != $task.uid or $owned[$entry.name] == null))
       | $entry.name] as $conflicts
    | if ($conflicts | length) > 0 and ($legacy | not)
      then error("refusing to overwrite unmanaged or replaced applications: " + ($conflicts | join(", ")))
      else . end
    | . + {
        names: ([$task.entries[].name] +
          [$task.previous[] as $old | $installed[$old.name] as $live
           | select($live != null and $live.kind == $old.kind
               and $live.kind != "l" and $live.uid == $task.uid) | $old.name] | unique),
        probes: ([$task.previous[] as $old | $installed[$old.name] as $live
          | select($live.kind == "d" and $live.uid == $task.uid)
          | $task.target + "/" + $old.name] | unique)
      }
    | select($legacy or (.names | length > 0))
  '';
  legacyLink =
    path:
    "[[ -L ${path} && $(readlink -- ${path}) == ${lib.strings.storeDir}/*-system-applications/Applications ]]";
  readRecords = fields: input: body: ''
    # Keep the producer status so a failed decode cannot look like EOF
    exec {records_fd}< <(jq --raw-output0 ${
      lib.strings.escapeShellArg (
        ".[] | (" + lib.strings.concatMapAttrsStringSep ", " (_: value: "(${value})") fields + ")"
      )
    } <<< "${input}")
    records_pid=$!
    while ${
      lib.strings.concatMapAttrsStringSep " && " (name: _: ''IFS= read -r -d "" ${name}'') fields
    }; do
      ${body}
    done <&"$records_fd"
    exec {records_fd}<&-
    wait "$records_pid"
  '';
}
