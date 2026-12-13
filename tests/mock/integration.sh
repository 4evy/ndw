# shellcheck shell=bash
set -euo pipefail
shopt -s inherit_errexit
trap 'echo "Failed at line $LINENO: $BASH_COMMAND" >&2' ERR
: "${first:?}" "${second:?}" "${empty:?}" "${nixBin:?}" "${out:?}"
test "$(id -u)" != 0
root=$(pwd -P)/machine
profile=$root/nix/var/nix/profiles/system
state=$root/nix/var/nix/gcroots/darwin
apps="$root/Applications/Nix Apps"
fonts=$root/Library/Fonts/ndw
bundle="$apps/Local Test.app"
job=$root/Library/LaunchDaemons/org.nixos.local-test.plist
mkdir -p "$root"/{etc,run,bin,home,tmp,Applications,Library/LaunchDaemons} "${profile%/*}" flake

# Use a private store and real nix, nix-store and nix-env. The activator
# starts with env -i, so both processes need the same store configuration
cat > "$root/env" <<EOF_ENV
export HOME=$root/home TMPDIR=$root/tmp NIX_REMOTE=local
export NIX_STORE_DIR=$root/store NIX_STATE_DIR=$root/nix/var/nix
export NIX_LOG_DIR=$root/log NIX_CONF_DIR=$root/etc
export NIX_CONFIG='substituters =
build-users-group =
experimental-features = nix-command flakes'
EOF_ENV
# shellcheck disable=SC1091
source "$root/env"

# Only emulate the service registry. Execute the actual plist argument
# vector, including the store wait, launcher, script and literal arguments
cat > "$root/bin/launchctl" <<'EOF_JOB'
#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case $1 in
  print) [[ $2 == system || -f ${2#system/}.loaded ]] ;;
  enable) test "$2" = "system/${2#system/}" ;;
  bootout)
    test "$2" = --wait
    rm "${3#system/}.loaded"
    ;;
  bootstrap)
    test "$2" = system
    label=$(/usr/bin/plutil -extract Label raw -o - -- "$3")
    test "$label" = org.nixos.local-test
    test ! -f "$label.loaded"
    if [[ -e fail-once ]]; then rm fail-once; exit 1; fi
    /usr/bin/plutil -extract ProgramArguments json -o - -- "$3" | jq --raw-output0 '.[]' > args
    argv=()
    while IFS= read -r -d '' arg; do argv+=("$arg"); done < args
    "${argv[@]}" >> starts
    cp "$3" "$label.loaded"
    ;;
  *) exit 99 ;;
esac
EOF_JOB
chmod +x "$root/bin/launchctl"

# Bind system locations to the temporary Mac and map root to the builder
install_system() {
  local source=$1 name=$2
  mkdir "$name"
  ln -s "$source"/{etc,files.json,Fonts,launchd,metadata.json,sw} "$name/"
  jq --argjson uid "$(id -u)" --argjson gid "$(id -g)" \
    '.[0] |= (.uid = $uid | .gid = $gid)' "$source/applications.json" > "$name/applications.json"
  # shellcheck disable=SC2016
  substitute "$source/activate" "$name/activate" \
    --replace-fail '$(id --user) != 0' '$(id --user) == 0' \
    --replace-fail /nix/var/nix/profiles/default/bin "$nixBin" \
    --replace-fail /nix/var/nix "$root/nix/var/nix" \
    --replace-fail NIX_REMOTE=daemon "source $root/env" \
    --replace-fail /run/current-system "$root/run/current-system" \
    --replace-fail /Library/LaunchDaemons "$root/Library/LaunchDaemons" \
    --replace-fail /Library/Fonts "$root/Library/Fonts" \
    --replace-fail /bin/launchctl "$root/bin/launchctl" \
    --replace-fail owner=0 "owner=$(id -u)" \
    --replace-fail '/Applications/Nix Apps' "$apps" \
    --replace-fail "$(readlink -f "$source/applications.json")" '"$system/applications.json"'
  sed -Ei "s|([^[:alnum:]_])/etc|\\1$root/etc|g" "$name/activate"
  chmod +x "$name/activate"
  nix-store --add "$name"
}

# shellcheck disable=SC2016
substitute "$first/sw/bin/darwin" darwin \
  --replace-fail 'as_root=(/usr/bin/sudo --set-home --user=root --)' 'as_root=()' \
  --replace-fail /nix/var/nix/profiles/default/bin "$nixBin" \
  --replace-fail /nix/var/nix "$root/nix/var/nix" \
  --replace-fail /run/current-system "$root/run/current-system" \
  --replace-fail '!= /nix/store ' "!= $NIX_STORE_DIR " \
  --replace-fail 'nix-store --store daemon' 'nix-store --store local'
chmod +x darwin
one=$(install_system "$first" one)
two=$(install_system "$second" two)
three=$(install_system "$empty" three)
cat > flake/flake.nix <<EOF_FLAKE
{
  outputs = _: {
    darwin.configurations."mac.test".system = builtins.storePath "$one";
    darwin.configurations."mac.test".options.example = {
      unused = throw "forced a sibling";
      enable = {
        _type = "option";
        type.description = "boolean";
        description = "Example feature";
        declarations = [ "module.nix" ];
        files = [ "host.nix" ];
        isDefined = true;
        value = true;
        default = false;
      };
    };
    darwinConfigurations."mac.test" = throw "wrong namespace";
    darwinConfigurations.other.system = builtins.storePath "$two";
    darwin.configurations.unrelated = throw "unexpected evaluation";
  };
}
EOF_FLAKE

rejects() {
  local expected=$1
  shift
  if ./darwin "$@" > log 2>&1; then echo "Unexpected success: $*" >&2; exit 1; fi
  grep -F -- "$expected" log || { cat log >&2; exit 1; }
}

echo "Check and preview without changing the machine"
host=(--flake 'path:./flake#mac.test' --impure)
rejects 'no metadata' version
./darwin option example "${host[@]}" > group
grep -Fx example.enable group
./darwin option --json example.enable "${host[@]}" | jq -e '
  .value == true and .default == false and .type == "boolean"
  and .declarations == ["module.nix"] and .files == ["host.nix"]'
./darwin option example.enable "${host[@]}" > info
grep -F 'Example feature' info
grep -F 'host.nix' info
rejects 'missing' option example.missing "${host[@]}"
./darwin check "${host[@]}"
./darwin switch --dry --diff never "${host[@]}" > preview
test "$(cat preview)" = "$one"
rejects 'activation cancelled' switch --ask --diff never "${host[@]}" </dev/null
test ! -L "$profile"
test ! -L "$root/etc/ndw test"
test ! -e "$job"
test ! -e "$apps"
test ! -e "$fonts"
test ! -e "$state"
test ! -e flake/flake.lock

echo "Reject font conflicts without changing the destination"
mkdir -p "$root/Library/Fonts" foreign
ln -s "$PWD/foreign" "$fonts"
rejects 'unexpected font directory' check --store-path "$one"
rm "$fonts"
mkdir "$fonts"
font=$(basename "$one"/Fonts/*.ttf)
printf first > "$fonts/$font"
rejects 'unmanaged or changed font' check --store-path "$one"
rm "$fonts/$font"
rmdir "$fonts"

echo "Switch from a local flake and read the real Nix profile"
./darwin switch "${host[@]}"
test "$profile" -ef "$one"
test "$root/run/current-system" -ef "$one"
./darwin version --json | cmp - "$one/metadata.json"
./darwin version > metadata
grep -F 'Configuration  unknown' metadata
test "$(cat "$root/etc/ndw test")" = first
test "$(cat "$bundle/Contents/marker")" = first
test "$(find "$fonts" -type f | wc -l)" -eq 2
test "$(cat "$fonts/$font")" = first
test "$(stat -c %a "$fonts/$font")" = 644
printf edited > "$fonts/$font"
rejects 'unmanaged or changed font' check --store-path "$one"
test "$(cat "$fonts/$font")" = edited
printf first > "$fonts/$font"
# shellcheck disable=SC2016
test "$(cat "$root/bin/starts")" = 'first<two words><><$HOME>'
cmp "$job" "$root/bin/org.nixos.local-test.loaded"
rejects 'no previous generation' rollback

echo "Reconcile permissions without restarting an unchanged job"
chmod 600 "$job"
chmod -R u+w "$bundle"
./darwin switch --store-path "$one"
test "$(stat -c %a "$job")" = 644
test "$(wc -l < "$root/bin/starts")" -eq 1
test ! -L "$profile-2-link"

echo "Reject externally changed applications and jobs before deployment"
chmod u+w "$bundle"
mv "$bundle" saved-app
ln -s "$PWD/saved-app" "$bundle"
rejects 'unmanaged or replaced applications' switch --store-path "$two"
test -L "$bundle"
rm "$bundle"
mv saved-app "$bundle"
/usr/bin/plutil -replace Label -string foreign -- "$job"
rejects 'unmanaged job' switch --store-path "$two"
test "$(/usr/bin/plutil -extract Label raw -o - -- "$job")" = foreign
test "$(cat "$root/etc/ndw test")" = first
test ! -L "$state/pending/${two##*/}"
cp "$root/bin/org.nixos.local-test.loaded" "$job"

echo "Fail an upgrade after installation, restore the previous daemon and retry"
# rsync installs read-only bundles. Allow the unprivileged test owner
# to probe and replace their contents as root would
chmod -R u+w "$bundle"
touch "$root/bin/fail-once"
rejects 'failed to bootstrap launchd job' switch --store-path "$two"
test "$profile" -ef "$one"
test "$state/current" -ef "$one"
test "$state/pending/${two##*/}" -ef "$two"
test "$(cat "$bundle/Contents/marker")" = second
test ! -e "$fonts/$font"
test "$(cat "$fonts"/*.ttf)" = second
cmp "$job" "$one/launchd/daemons/org.nixos.local-test.plist"
cmp "$job" "$root/bin/org.nixos.local-test.loaded"
test "$(wc -l < "$root/bin/starts")" -eq 2
./darwin repair
test "$(cat "$root/etc/ndw test")" = first
chmod -R u+w "$bundle"
./darwin switch --flake path:./flake#other --impure
test "$profile" -ef "$two"
# shellcheck disable=SC2016
test "$(tail -1 "$root/bin/starts")" = 'second<two words><><$HOME>'
test ! -L "$state/pending/${two##*/}"

echo "Prune owned files, preserve neighbors and roll back"
chmod -R u+w "$bundle"
touch "$apps/unrelated"
touch "$fonts/unrelated"
printf edited > "$fonts"/*.otf
./darwin switch --store-path "$three"
test -f "$fonts/unrelated"
test "$(cat "$fonts"/*.otf)" = edited
test "$(find "$fonts" -name '*.ttf' | wc -l)" -eq 0
rm "$fonts"/*.otf
test ! -e "$bundle"
test -f "$apps/unrelated"
test ! -e "$job"
test ! -e "$root/bin/org.nixos.local-test.loaded"
./darwin generations > actual
test "$(awk '{print $1}' actual)" = $'1\n2\n3'
grep -E '^[[:space:]]*3 .+\(current\)$' actual
./darwin rollback
test "$(cat "$fonts"/*.ttf)" = second
test "$(cat "$fonts"/*.otf)" = constant
test "$profile" -ef "$two"
test "$(cat "$bundle/Contents/marker")" = second
cmp "$job" "$root/bin/org.nixos.local-test.loaded"
chmod -R u+w "$bundle"
./darwin switch -G 1
test "$(cat "$fonts/$font")" = first
test "$profile" -ef "$one"
test "$(cat "$bundle/Contents/marker")" = first
test "$(cat "$root/etc/ndw test")" = first
test "$(wc -l < "$root/bin/starts")" -eq 5
rejects 'cannot resolve generation' rollback --generation 4
rejects 'positive generation' rollback --generation 0
test "$profile" -ef "$one"
test "$state/current" -ef "$one"
test -z "$(find "$TMPDIR" -name 'darwin-build.*' -print)"
touch "$out"
