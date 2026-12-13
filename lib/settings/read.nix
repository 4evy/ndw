{
  lib,
  module,
  render,
  settingsScripts,
}:
let
  keyId = key: "${key.domain}|${lib.trivial.boolToString key.byHost}|${key.scope}";

  isNumber = value: lib.trivial.isInt value || lib.trivial.isFloat value;
  truthy = value: value != false && value != 0 && value != null;

  same =
    actual: expected:
    if actual == null then
      false
    else if lib.trivial.isBool expected || lib.trivial.isBool actual then
      !(lib.strings.isString actual || lib.attrsets.isAttrs actual || lib.lists.isList actual)
      && truthy actual == truthy expected
    else if lib.trivial.isInt expected && lib.trivial.isInt actual then
      actual == expected
    else if isNumber expected && isNumber actual then
      (if actual > expected then actual - expected else expected - actual) < 1.0e-6
    else if lib.attrsets.isAttrs expected && lib.attrsets.isAttrs actual then
      lib.attrsets.attrNames expected == lib.attrsets.attrNames actual
      && lib.lists.all (name: same actual.${name} expected.${name}) (lib.attrsets.attrNames expected)
    else if lib.lists.isList expected && lib.lists.isList actual then
      lib.lists.length expected == lib.lists.length actual
      && lib.lists.all lib.trivial.id (lib.lists.zipListsWith same actual expected)
    else
      actual == expected;

  opMatches =
    get: op:
    let
      stored = get op.key;
    in
    if op.op == "write" then
      same stored op.value
    else if op.op == "delete" then
      stored == null
    else if op.op == "setMembers" then
      lib.lists.all (
        item: lib.lists.elem item (if lib.lists.isList stored then stored else [ ]) == op.members.${item}
      ) (lib.attrsets.attrNames op.members)
    else if op.op == "writeFlags" then
      let
        value = if stored == null then op.absent else stored;
      in
      lib.trivial.isInt value && lib.trivial.bitAnd value op.mask == op.bits
    else if op.op == "mergeDict" then
      let
        entries = if lib.attrsets.isAttrs stored then stored else { };
      in
      # an entry that is only switched off matches one that isn't there
      lib.lists.all (
        name:
        same (entries.${name} or null) op.entries.${name}
        || (!(entries ? ${name}) && op.entries.${name} == { enabled = false; })
      ) (lib.attrsets.attrNames op.entries)
    else
      false;

  appliedThroughCommand =
    setting: lib.lists.any (op: op.op == "run") (setting.plan (lib.lists.head setting.codec.examples));

  fromChoices =
    setting: get:
    let
      opsOf = value: lib.lists.filter (op: op ? key) (setting.codec.encode setting.keys value);
      matching = lib.lists.filter (
        value: opsOf value != [ ] && lib.lists.all (opMatches get) (opsOf value)
      ) setting.codec.examples;
      writes = value: lib.lists.count (op: op.op != "delete") (opsOf value);
    in
    if matching == [ ] then
      null
    else
      lib.lists.head (lib.lists.sort (a: b: writes a > writes b) matching);

  fromOutput =
    setting: output:
    let
      values = setting.reads.values or null;
      name = lib.lists.findFirst (name: lib.toString values.${name} == output.raw) null (
        lib.attrsets.attrNames values
      );
    in
    if output == null || output.raw == "" then
      null
    else if values != null then
      (if name == null then null else setting.codec.fromName name)
    else if setting.reads ? parse then
      (if output ? json then setting.reads.parse output.json else null)
    else if setting.codec.kind == "string" then
      output.raw
    else
      output.json or output.raw;

  # a value written by deleting every key is what macOS falls back to
  codecDefault =
    setting:
    let
      keyOps = value: lib.lists.filter (op: op ? key) (setting.codec.encode setting.keys value);
    in
    lib.lists.findFirst
      (value: keyOps value != [ ] && lib.lists.all (op: op.op == "delete") (keyOps value))
      null
      (
        if
          lib.lists.elem setting.codec.kind [
            "bool"
            "enum"
          ]
        then
          setting.codec.examples
        else
          [ ]
      );

  isDefault =
    state: option: setting: value:
    let
      default = state.defaults.${option} or (codecDefault setting);
      encode = setting.codec.encode setting.keys;
    in
    default != null
    && setting.codec.kind != "snapshot"
    && setting.option.type.check default
    && encode default == encode value;

  valueOf =
    state: option: setting:
    let
      get =
        key: if key.name == null then null else (state.domains.${keyId key} or { }).${key.name} or null;
      readers = [
        (_: if setting.reads != null then fromOutput setting (state.reads.${option} or null) else null)
        (_: if setting.codec ? decode then setting.codec.decode setting.keys get else null)
        (
          _:
          if
            lib.lists.elem setting.codec.kind [
              "bool"
              "enum"
            ]
            && !(appliedThroughCommand setting)
          then
            fromChoices setting get
          else
            null
        )
        (_: state.ui.${option} or null)
      ];
      valid = value: value != null && setting.option.type.check value;
    in
    lib.lists.findFirst valid null (lib.lists.map (reader: reader null) readers);
  simulate =
    ops:
    let
      apply =
        domains: op:
        let
          id = keyId op.key;
          stored = (domains.${id} or { }).${op.key.name} or null;
          set =
            value:
            domains
            // {
              ${id} = (domains.${id} or { }) // {
                ${op.key.name} = value;
              };
            };
        in
        if op.op == "write" then
          set op.value
        else if op.op == "delete" then
          domains // { ${id} = lib.attrsets.removeAttrs (domains.${id} or { }) [ op.key.name ]; }
        else if op.op == "mergeDict" then
          set (lib.attrsets.recursiveUpdate (if lib.attrsets.isAttrs stored then stored else { }) op.entries)
        else if op.op == "setMembers" then
          set (
            lib.lists.filter (item: op.members.${item} or true) (
              if lib.lists.isList stored then stored else [ ]
            )
            ++ lib.lists.filter (
              item: op.members.${item} && !(lib.lists.elem item (if lib.lists.isList stored then stored else [ ]))
            ) (lib.attrsets.attrNames op.members)
          )
        else if op.op == "writeFlags" then
          set (
            lib.trivial.bitOr (lib.trivial.bitAnd (if stored == null then op.absent else stored) (
              lib.trivial.bitNot op.mask
            )) op.bits
          )
        else
          domains;
    in
    {
      domains = lib.lists.foldl' apply { } (lib.lists.filter (op: op ? key && op.key.name != null) ops);
    };
in
{
  /**
    Report codec examples whose simulated writes cannot be read back

    Return problem strings, with an empty list indicating no detected mismatch.
    Compare encoded plans rather than requiring the decoded label to be
    identical. Skip snapshots, whole-domain keys, explicit readers, and codecs
    without a decoder or inferable boolean or enum mapping. This checks pure
    simulated storage, not behavior on a running macOS system

    # Inputs

    `tree`
    : Catalog tree to inspect

    # Type

    ```
    readsBack :: Catalog -> [String]
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.read.readsBack` usage example

    ```nix
    s.read.readsBack s.catalog
    ```

    :::
  */
  readsBack =
    tree:
    let
      readable =
        setting:
        setting.reads == null
        && setting.codec.kind != "snapshot"
        && lib.lists.all (key: key.name != null) (lib.attrsets.attrValues setting.keys)
        && (
          setting.codec ? decode
          || (
            lib.lists.elem setting.codec.kind [
              "bool"
              "enum"
            ]
            && !(appliedThroughCommand setting)
          )
        );
      check =
        leaf: value:
        let
          option = lib.strings.concatStringsSep "." leaf.path;
          encode = leaf.entry.codec.encode leaf.entry.keys;
          read = valueOf (simulate (encode value)) option leaf.entry;
        in
        lib.lists.optional (
          read == null || encode read != encode value
        ) "${option} = ${lib.strings.toJSON value} reads back as ${lib.strings.toJSON read}";
    in
    lib.lists.concatMap (leaf: lib.lists.concatMap (check leaf) leaf.entry.codec.examples) (
      lib.lists.filter (leaf: readable leaf.entry) (module.settingsIn tree)
    );

  /**
    Generate a macOS script that prints collected preference state as JSON

    Export relevant preference domains and run explicit readers. Optionally save
    snapshot plists. The script uses temporary files with an EXIT cleanup trap.
    Its JSON output is suitable for `current.collected`. Evaluation only
    generates source. Executing it reads the current user or root context and
    may write snapshot files

    # Inputs

    `tree`
    : Catalog tree

    `scope`
    : Optional `"user"` or `"system"` filter, defaulting to null for both

    `only`
    : Dotted option path prefix, defaulting to an empty string. Matching is a
      string prefix, so append a dot when selecting a whole subtree

    `snapshots`
    : Optional output directory. Each snapshot uses the last option path
      component as its subdirectory name, which may collide across subtrees

    `capture`
    : Optional `{ option, directory }` selecting one snapshot setting by its
      exact dotted path. The setting must pass the scope and prefix filters

    # Type

    ```
    collect :: AttrSet -> String
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.read.collect` usage example

    ```nix
    s.read.collect { tree = s.catalog; scope = "user"; only = "applications.finder."; }
    ```

    :::
  */
  collect =
    {
      tree,
      scope ? null,
      only ? "",
      snapshots ? null,
      capture ? null,
    }:
    let
      all = lib.lists.filter (
        leaf:
        (scope == null || leaf.entry.scope == scope)
        && lib.strings.hasPrefix only (lib.strings.concatStringsSep "." leaf.path)
      ) (module.settingsIn tree);
      captureLeaf = lib.lists.findFirst (
        leaf: option leaf == capture.option
      ) (throw "no option ${capture.option}") all;
      leaves =
        if capture == null then
          all
        else if captureLeaf.entry.codec.kind != "snapshot" then
          throw "${capture.option} isn't a snapshot setting; set it in your configuration instead"
        else
          [ captureLeaf ];
      snapshotDirectory =
        leaf: if capture != null then capture.directory else "${snapshots}/${lib.lists.last leaf.path}";
      option = leaf: lib.strings.concatStringsSep "." leaf.path;
      keys = lib.lists.filter (key: key.name != null) (
        lib.lists.concatMap (leaf: lib.attrsets.attrValues leaf.entry.keys) leaves
      );
      domains = lib.lists.imap0 (at: group: {
        id = keyId (lib.lists.head group);
        file = "domain-${lib.toString at}.plist";
        key = lib.lists.head group;
        keys = lib.lists.unique (lib.lists.map (key: key.name) group);
      }) (lib.attrsets.attrValues (lib.lists.groupBy keyId keys));
      readers = lib.lists.imap0 (at: leaf: {
        option = option leaf;
        file = "read-${lib.toString at}.txt";
        inherit (leaf.entry.reads) command;
      }) (lib.lists.filter (leaf: leaf.entry.reads != null) leaves);
      captured = lib.lists.optionals (snapshots != null || capture != null) (
        lib.lists.imap0 (at: leaf: {
          option = option leaf;
          directory = snapshotDirectory leaf;
          files = lib.lists.imap0 (index: stored: {
            file = "snapshot-${lib.toString at}-${lib.toString index}.plist";
            source = stored.value;
            key = stored.value.name;
            out = "${stored.name}.plist";
          }) (lib.attrsets.attrsToList leaf.entry.keys);
        }) (lib.lists.filter (leaf: leaf.entry.codec.kind == "snapshot") leaves)
      );
      manifest = {
        domains = lib.lists.map (domain: lib.attrsets.removeAttrs domain [ "key" ]) domains;
        reads = lib.lists.map (reader: lib.attrsets.removeAttrs reader [ "command" ]) readers;
        snapshots = lib.lists.map (snapshot: { inherit (snapshot) option directory; }) captured;
      };
      q = lib.strings.escapeShellArg;
      snapshotScript =
        snapshot: file:
        let
          destination = "${snapshot.directory}/${file.out}";
          directory = lib.filesystem.dirOf destination;
          path = lib.strings.replaceStrings [ "." ] [ "\\." ] file.key;
        in
        "/bin/bash -euc "
        + q ''
          source_file=$1
          /bin/mkdir -p -- ${q directory}
          work=$(/usr/bin/mktemp -d -- ${q "${directory}/.darwin-settings.XXXXXXXX"})
          trap '/bin/rm -rf -- "$work"' EXIT
          ${
            if file.key == null then
              ''
                /usr/bin/plutil -convert xml1 -o "$work/snapshot.plist" -- "$source_file"
              ''
            else
              ''
                /usr/bin/plutil -create xml1 -- "$work/snapshot.plist"
                if /usr/bin/plutil -type ${q path} -- "$source_file" >/dev/null 2>&1; then
                  stored=$(/usr/bin/plutil -extract ${q path} xml1 -o - -- "$source_file")
                  /usr/bin/plutil -replace ${q path} -xml "$stored" -- "$work/snapshot.plist"
                else
                  /usr/bin/plutil -lint -- "$source_file" >/dev/null
                fi
              ''
          }
          ${settingsScripts}/bin/mv --force --no-target-directory -- "$work/snapshot.plist" ${q destination}
          printf 'wrote %s\n' ${q destination} >&2
        ''
        + " snapshot \"$dir\"/${file.file} || exit 1";
    in
    lib.strings.concatStringsSep "\n" (
      [
        "dir=$(/usr/bin/mktemp -d) || exit 1"
        ''trap '/bin/rm -rf -- "$dir"' EXIT''
      ]
      ++ lib.lists.map (
        domain: "${render.export domain.key "\"$dir\"/${domain.file}"} 2>/dev/null"
      ) domains
      ++ lib.lists.map (reader: "( ${reader.command} ) > \"$dir\"/${reader.file} 2>/dev/null &") readers
      ++ lib.lists.concatMap (
        snapshot:
        lib.lists.map (
          file: "${render.export file.source "\"$dir\"/${file.file}"} 2>/dev/null"
        ) snapshot.files
      ) captured
      ++ lib.lists.concatMap (snapshot: lib.lists.map (snapshotScript snapshot) snapshot.files) captured
      ++ [
        "wait"
        "printf '%s' ${q (lib.strings.toJSON manifest)} > \"$dir\"/manifest.json"
        "/usr/bin/osascript -l JavaScript ${settingsScripts}/preferences.js \"$dir\""
      ]
    );

  /**
    Convert collected state to Nix configuration text and a read summary

    Prefer an explicit command reader, then a codec decoder, inferable boolean
    or enum storage, and finally supplied UI values. Accept only values matching
    the setting's option type. Snapshot paths come from collected snapshot data

    By default omit known macOS defaults. An `against` configuration selects
    values differing from it, taking precedence over `all`. Unknown values are
    omitted and reported. Return `text`, `summary`, `nothingStored`, and
    `fromUI` as strings. This function interprets supplied state without running
    readers or opening System Settings

    # Inputs

    `tree`
    : Catalog tree

    `collected`
    : State record, defaulting to `{}`. Optional fields are `domains`, `reads`,
      `ui`, `snapshots`, and `defaults`. Domains use IDs of the form
      `domain|true-or-false|scope` and map preference keys to values. Other
      fields use dotted option paths. Reader outputs contain `raw` and optional
      `json`

    `recorded`
    : Optional directory of `<build>.json` default-value records

    `build`
    : Optional macOS build string. Select the exact recorded build or the latest
      lexicographically earlier record. Null selects no recorded defaults

    `scope`
    : Optional `"user"` or `"system"` filter, defaulting to both

    `against`
    : Optional nested configuration to compare with

    `againstFile`
    : Optional comparison filename used only in the summary

    `only`
    : Dotted option path string prefix, defaulting to an empty string

    `all`
    : Include known default values, defaulting to false

    `uiRead`
    : Whether UI values were collected, defaulting to false. This affects
      summary wording and does not trigger UI reads

    # Type

    ```
    current :: AttrSet -> { text :: String; summary :: String; nothingStored :: String; fromUI :: String; }
    ```

    # Examples
    :::{.example}
    ## `lib.darwin.settings.read.current` usage example

    ```nix
    s.read.current {
      tree = s.catalog;
      all = true;
      collected.domains."NSGlobalDomain|false|user".AppleShowAllExtensions = true;
    }
    ```

    :::
  */
  current =
    {
      tree,
      collected ? { },
      recorded ? null,
      build ? null,
      scope ? null,
      against ? null,
      againstFile ? null,
      only ? "",
      all ? false,
      uiRead ? false,
    }:
    let
      # the defaults recorded on this macOS build, or on the latest one
      # recorded before it
      builds = lib.lists.sort (a: b: a < b) (
        lib.lists.map (lib.strings.removeSuffix ".json") (
          lib.attrsets.attrNames (
            lib.attrsets.optionalAttrs (recorded != null) (lib.filesystem.readDir recorded)
          )
        )
      );
      defaultsBuild =
        if lib.lists.elem build builds then
          build
        else
          lib.lists.findFirst (recordedBuild: build != null && recordedBuild < build) null (
            lib.lists.reverseList builds
          );
      recordedDefaults = lib.attrsets.optionalAttrs (defaultsBuild != null) {
        defaults = lib.trivial.importJSON (recorded + "/${defaultsBuild}.json");
      };
      state = {
        domains = { };
        reads = { };
        ui = { };
        snapshots = { };
        defaults = { };
      }
      // recordedDefaults
      // collected;
      readScope =
        scopeName:
        let
          leaves = lib.lists.filter (
            leaf:
            leaf.entry.scope == scopeName
            && lib.strings.hasPrefix only (lib.strings.concatStringsSep "." leaf.path)
          ) (module.settingsIn tree);
          read = lib.lists.map (
            leaf:
            let
              option = lib.strings.concatStringsSep "." leaf.path;
            in
            leaf
            // {
              inherit option;
              value =
                if leaf.entry.codec.kind == "snapshot" then
                  (if state.snapshots ? ${option} then /. + state.snapshots.${option} else null)
                else
                  valueOf state option leaf.entry;
            }
          ) leaves;
          known = lib.lists.filter (leaf: leaf.value != null) read;
          compared = against;
          atDefault = lib.lists.filter (leaf: isDefault state leaf.option leaf.entry leaf.value) known;
          changed =
            if against != null then
              lib.lists.filter (leaf: lib.attrsets.attrByPath leaf.path null compared != leaf.value) known
            else if all then
              known
            else
              lib.lists.filter (leaf: !(isDefault state leaf.option leaf.entry leaf.value)) known;
        in
        {
          values = lib.attrsets.updateManyAttrsByPath (lib.lists.map (leaf: {
            inherit (leaf) path;
            update = _: leaf.value;
          }) changed) { };
          read = lib.lists.length known;
          changed = lib.lists.length changed;
          atDefault = lib.lists.length atDefault;
          defaultKnown = lib.lists.count (
            leaf: (state.defaults ? ${leaf.option}) || codecDefault leaf.entry != null
          ) known;
          unread = lib.lists.map (leaf: {
            inherit (leaf) option;
            ui = leaf.entry.verify != null;
            snapshot = leaf.entry.codec.kind == "snapshot";
          }) (lib.lists.filter (leaf: leaf.value == null) read);
        };
      scopes = lib.attrsets.genAttrs (
        if scope == null then
          [
            "user"
            "system"
          ]
        else
          [ scope ]
      ) readScope;
      total =
        field: lib.lists.foldl' (sum: result: sum + result.${field}) 0 (lib.attrsets.attrValues scopes);
      unread = lib.lists.concatMap (result: result.unread) (lib.attrsets.attrValues scopes);
      nothingStored = lib.lists.filter (missing: !missing.snapshot) unread;
      fromUI = lib.lists.filter (missing: missing.ui) nothingStored;
      snapshotsSkipped = lib.lists.count (missing: missing.snapshot) unread;
      noDefault = total "read" - total "defaultKnown";
      count =
        n: one: many:
        "${lib.toString n} ${if n == 1 then one else many}";
    in
    {
      text = lib.generators.toPretty { } (
        lib.lists.foldl' lib.attrsets.recursiveUpdate { } (
          lib.attrsets.mapAttrsToList (_: result: result.values) scopes
        )
      );
      summary = lib.strings.concatStrings [
        "${lib.toString (total "read")} settings read"
        (
          if againstFile != null then
            ", ${lib.toString (total "changed")} differ from ${againstFile}"
          else
            lib.strings.optionalString (!all) (
              ", ${lib.toString (total "atDefault")} at macOS's default left out"
              +
                lib.strings.optionalString (noDefault > 0)
                  " (${count noDefault "has" "have"} no known default${
                     lib.strings.optionalString (defaultsBuild == null) ". None recorded for this macOS yet"
                   })"
            )
        )
        (lib.strings.optionalString (nothingStored != [ ]) (
          ". ${count (lib.lists.length nothingStored) "has" "have"} nothing stored"
          + lib.strings.optionalString (
            fromUI != [ ] && !uiRead
          ) " (${lib.toString (lib.lists.length fromUI)} need System Settings to read their state)"
        ))
        (lib.strings.optionalString (
          snapshotsSkipped > 0
        ) ". ${lib.toString snapshotsSkipped} snapshots skipped (--snapshots)")
      ];
      nothingStored = lib.strings.concatMapStringsSep "\n" (missing: "  ${missing.option}") nothingStored;
      fromUI = lib.toString (lib.lists.map (missing: missing.option) fromUI);
    };
}
