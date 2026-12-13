# shellcheck shell=bash
: "${first:?}" "${second:?}" "${broken:?}" "${out:?}"
set -euo pipefail
trap 'echo "Failed at $BASH_COMMAND" >&2' ERR

root=$PWD/machine
state=$root/nix/var/nix/gcroots/darwin
profile=$root/nix/var/nix/profiles/system
mkdir -p "$root"/{etc/ndw,run,bin,nix/var/nix/profiles/default/bin}

# The production shebang clears the environment, so bind the build directory
# into disposable copies. Preserve relative references like $system/etc
install_system() {
  local source=$1 target=$2
  mkdir "$target"
  ln -s "$source"/{etc,files.json,launchd} "$target/"
  # shellcheck disable=SC2016
  substitute "$source/activate" "$target/activate" \
    --replace-fail '$(id --user) != 0' '$(id --user) == 0' \
    --replace-fail /nix/var/nix "$root/nix/var/nix" \
    --replace-fail /run/current-system "$root/run/current-system" \
    --replace-fail /usr/sbin/networksetup "$root/bin/networksetup" \
    --replace-fail /usr/sbin/scutil "$root/bin/scutil"
  sed -Ei "s|([^[:alnum:]_])/etc|\\1$root/etc|g" "$target/activate"
  chmod +x "$target/activate"
}

install_system "$first" "$root/first"
install_system "$second" "$root/second"
install_system "$broken" "$root/broken"
touch "$root/broken/fail"

cat > "$root/bin/scutil" <<'EOF'
#!/bin/sh
set -eu
file=$(dirname "$0")/$2
case $1 in
  --get) cat "$file" ;;
  --set) echo "$3" >> "$file" ;;
  *) exit 1 ;;
esac
EOF
cat > "$root/bin/networksetup" <<'EOF'
#!/bin/sh
set -eu
case $1 in
  -listallnetworkservices) printf 'Header\n*Wi-Fi\nEthernet\n' ;;
  -setdnsservers|-setsearchdomains) echo "$*" >> "$(dirname "$0")/network" ;;
  *) exit 1 ;;
esac
EOF
cat > "$root/nix/var/nix/profiles/default/bin/nix-env" <<'EOF'
#!/bin/sh
set -eu
test "$1" = --profile
if test -e "$2.fail"; then exit 31; fi
case $3 in
  --set)
    generation=1
    while test -L "$2-$generation-link"; do generation=$((generation + 1)); done
    ln -s "$4" "$2-$generation-link" ;;
  --switch-generation) generation=$4 ;;
  *) exit 1 ;;
esac
ln -sfn "$(basename "$2")-$generation-link" "$2"
EOF
chmod +x "$root/bin/"* "$root/nix/var/nix/profiles/default/bin/nix-env"

rejects() {
  local expected=$1
  shift
  if "$@" >log 2>&1; then
    echo "unexpected success: $*" >&2
    exit 1
  fi
  grep -F -- "$expected" log || { cat log >&2; exit 1; }
}

echo "preflight and ownership"
cd "$root"
rejects 'cannot be combined' first/activate --boot --check
rejects 'cannot be combined' first/activate --boot --profile "$profile"
rejects 'requires --profile' first/activate --generation 1
rejects 'needs a value' first/activate --profile --check
rejects 'no recoverable Darwin system' first/activate --boot
touch etc/static
rejects 'must be a symlink' first/activate --check
rm etc/static
mv etc/ndw outside
ln -s "$root/outside" etc/ndw
rejects 'unmanaged symlink' first/activate
test ! -L outside/value
rm etc/ndw
mv outside etc/ndw
printf foreign > etc/ndw/value
rejects 'unmanaged file' first/activate --check
rejects 'unmanaged file' first/activate
test ! -L "$state/incoming"
test ! -e "$state/events"
test "$(cat etc/ndw/value)" = foreign
printf original > etc/ndw/value
mkdir 'etc/ndw/value.before darwin'
rejects 'backup of managed file' first/activate
rmdir 'etc/ndw/value.before darwin'
touch first/deny
first/activate --check
rejects 'probing step probe (exit 13)' first/activate --profile "$profile"
rm first/deny
test ! -L "$state/pending/first"
test ! -L "$state/incoming"
test ! -L "$profile"
test ! -e etc/static
test ! -e bin/network
test ! -e "$state/events"

echo "initial switch"
first/activate --profile "$profile"
test "$profile" -ef first
test run/current-system -ef first
test "$(cat etc/ndw/value)" = first
test "$(cat 'etc/ndw/value.before darwin')" = original
test "$(cat "$state/events")" = $'prepare\napply'
test "$(cat bin/network)" = $'-setdnsservers Wi-Fi 192.0.2.1 192.0.2.2\n-setsearchdomains Wi-Fi Empty'

echo "lock contention and generation validation"
(
  flock --exclusive 9
  rejects 'another Darwin activation' first/activate --check
  rejects 'another Darwin activation' second/activate
) 9>>nix/var/nix/darwin-activation.lock
rejects 'does not select' second/activate --profile "$profile" --generation 1
rejects 'last successful system' second/activate --boot

echo "failed switch and boot recovery"
rejects 'applying step probe (exit 42)' broken/activate --profile "$profile"
test "$profile" -ef first
test "$state/current" -ef first
test "$state/pending/broken" -ef broken
test ! -L "$state/incoming"
test "$(cat etc/incomplete)" = pending
rm run/current-system
first/activate --boot
test run/current-system -ef first
test "$(cat etc/ndw/value)" = first
test ! -L etc/incomplete
test -L "$state/pending/broken"
test "$(cat "$state/events")" = $'prepare\napply\nprepare\napply'

echo "flat file to directory migration and rollback"
for suffix in '.orig' '.before-nix-darwin' '.before darwin'; do
  printf original > "etc/layout$suffix"
  rejects 'while its backup exists' second/activate
  test "$(cat "etc/layout$suffix")" = original
  rm "etc/layout$suffix"
done
second/activate --profile "$profile"
test "$profile" -ef second
test "$(cat etc/ndw/value)" = original
test "$(cat etc/layout/nested)" = second
test ! -L "$state/pending/broken"
touch etc/layout/foreign
rejects 'unmanaged content' first/activate --check
rm etc/layout/foreign
first/activate --profile "$profile" --generation 1
test "$profile" -ef first
test "$(cat etc/layout)" = flat
test "$(cat bin/HostName)" = mock
test "$(cat bin/LocalHostName)" = mock

echo "An early successful exit cannot publish an incomplete generation"
touch second/early
rejects 'stopped before completing applying step probe' second/activate --profile "$profile"
rm second/early
test "$profile" -ef first
test "$state/current" -ef first
test "$state/pending/second" -ef second
test run/current-system -ef first
first/activate --boot
test "$(cat etc/layout)" = flat

echo "Concurrent profile changes and failed profile commits"
touch second/race
rejects 'profile changed during activation' second/activate --profile "$profile"
rm second/race
test "$profile" -ef second
test "$state/current" -ef first
test run/current-system -ef first
test ! -L "$profile-3-link"
ln -sfn system-1-link "$profile"
touch "$profile.fail"
rejects 'updating the profile (exit 31)' second/activate --profile "$profile"
rm "$profile.fail"
test "$profile" -ef first
test run/current-system -ef second
test "$state/current" -ef first
test "$state/pending/second" -ef second
test ! -L "$state/incoming"
first/activate --boot
test run/current-system -ef first
test "$(cat etc/layout)" = flat

echo "Never guess the recovery target from broken or pending state"
ln -sfn missing "$state/current"
rejects 'no recoverable Darwin system' first/activate --boot
rm "$state/current"
ln -sfn system-2-link "$profile"
rejects 'pending activation' second/activate --boot
ln -sfn system-1-link "$profile"
first/activate --boot
test run/current-system -ef first
ln -sfn "$root/first" "$state/pending/second"
rejects 'unexpected target' second/activate --profile "$profile"
test "$state/current" -ef first
test "$profile" -ef first
test ! -L "$state/incoming"
rm "$state/pending/second"

echo "A corrupt manifest fails closed before changing any files"
rm first/files.json
echo '{' > first/files.json
rejects 'reading previous files.json' second/activate --profile "$profile"
test "$(cat etc/layout)" = flat
test ! -L "$state/pending/second"
test ! -L "$state/incoming"
rm first/files.json

echo "Recover ownership from the legacy immutable tree"
second/activate --profile "$profile"
test "$(cat etc/layout/nested)" = second
test "$(cat etc/ndw/value)" = original
test "$state/current" -ef second
touch "$out"
