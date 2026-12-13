# shellcheck shell=bash
set -euo pipefail
trap 'echo "Failed at line $LINENO: $BASH_COMMAND" >&2' ERR
: "${accounts:?}" "${bundle:?}" "${runtime:?}" "${expectedBrewfile:?}" "${out:?}"
export HOME=$PWD

id() {
  test "$1 $2" = "--user --"
  case $3 in
    alice) cat uid ;;
    retired) echo 805 ;;
    protected) echo 501 ;;
    *) exit 99 ;;
  esac
}

dscl() {
  if [[ $1 == -plist ]]; then
    case $4 in
      /Users/nobody) echo '{"dsAttrTypeStandard:NFSHomeDirectory":["/var/empty"]}' ;;
      /Users/alice) jq '{"dsAttrTypeStandard:NFSHomeDirectory":.}' homes ;;
      *) exit 99 ;;
    esac
    return
  fi
  test "$1" = .
  case $2 in
    -change)
      test "$*" = '. -change /Users/nobody NFSHomeDirectory /var/empty /var/empty'
      test ! -e denied ;;
    -read)
      case $3 in
        /Groups/example) test -f "$4" && echo "$4: $(cat "$4")" ;;
        /Groups/obsolete) echo 'PrimaryGroupID: 900' ;;
        /Groups/builtin) echo 'PrimaryGroupID: 20' ;;
        *) exit 99 ;;
      esac ;;
    -create)
      echo "$*" >> mutations
      if [[ $3 == /Groups/example ]]; then
        field=$4
        shift 4
        echo "$*" > "$field"
      fi ;;
    -delete) echo "$*" >> mutations ;;
    *) exit 99 ;;
  esac
}

sysadminctl() {
  test "$#" = 12
  test "$*" = '-addUser alice -UID 811 -GID 810 -fullName Test Account -home /Users/Test Account -shell /bin/zsh'
  echo create >> mutations
  if [[ ! -e silent-failure ]]; then echo 811 > uid; fi
}

createhomedir() {
  test "$*" = '-c -n /Local/Default -u alice'
  echo home >> mutations
}

launchctl() {
  [[ $1 == print && $2 == gui/811 ]] || exit 99
  return 1
}

as_owner() {
  test "$#" = 5
  test "$1 $2 $3 $4" = '--non-interactive --user=alice --set-home --'
  "$5"
}

# Run the step as a separate strict Bash process so negative assertions
# cannot suppress errexit inside a sourced step
export -f id dscl sysadminctl createhomedir launchctl as_owner
rejects() {
  local expected=$1
  shift
  if bash -euo pipefail "$@" > log 2>&1; then exit 1; fi
  grep -F "$expected" log || { cat log >&2; exit 1; }
}

version() { echo "${osVersion:-27.1}"; }
architecture() { echo "${arm64:-1}"; }
mount_runtime() {
  test "$1" = -t || exit 99
  if [[ -e mount-failed ]]; then return 1; fi
  ln -s private/var/run run
}
export -f version architecture mount_runtime

echo "Platform gating and synthetic runtime directory"
mkdir -p etc private/var/run
osVersion=26.5 rejects 'requires macOS 27' "$runtime" apply
osVersion=unknown rejects 'requires macOS 27' "$runtime" apply
arm64=0 rejects 'requires Apple silicon' "$runtime" apply
bash -euo pipefail "$runtime" check
test ! -e etc/synthetic.d
mkdir run
rejects 'must resolve to' "$runtime" apply
rmdir run
mkdir etc/synthetic.d
printf foreign > etc/synthetic.d/darwin.conf
rejects 'refusing to overwrite' "$runtime" apply
test "$(cat etc/synthetic.d/darwin.conf)" = foreign
rm etc/synthetic.d/darwin.conf
touch mount-failed
rejects 'try restarting' "$runtime" apply
test "$(cat etc/synthetic.d/darwin.conf)" = $'run\tprivate/var/run'
test "$(stat -c %a etc/synthetic.d/darwin.conf)" = 644
test ! -L run
rm mount-failed
bash -euo pipefail "$runtime" apply
test run -ef private/var/run
printf 'run\tprivate/var/run' > etc/synthetic.conf
rejects 'conflicting or duplicate' "$runtime" check
rm etc/synthetic.d/darwin.conf
bash -euo pipefail "$runtime" apply
test ! -e etc/synthetic.d/darwin.conf
for entry in run 'run private/var/run' $'run\t/run' $'run\t/etc'; do
  printf '%s\n' "$entry" > etc/synthetic.conf
  rejects 'conflicting or duplicate' "$runtime" apply
done

echo "Directory Services permission checks and silent account creation failure"
touch denied
bash -euo pipefail "$accounts" check
rejects 'permission denied before activation' "$accounts" apply
test ! -e mutations
rm denied
touch silent-failure
rejects 'to create user alice' "$accounts" apply
test ! -e uid
test "$(cat PrimaryGroupID)" = 810
test "$(cat GroupMembership)" = 'alice bob'
test "$(tail -1 mutations)" = create

echo "Retry creation, leave the existing group and protected records alone"
rm silent-failure
bash -euo pipefail "$accounts" apply
test "$(cat uid)" = 811
test "$(grep -c '^home$' mutations)" = 1
test "$(grep -c 'GroupMembership' mutations)" = 1
grep -Fx '. -create /Users/alice UserShell /bin/zsh' mutations
grep -Fx '. -delete /Users/retired' mutations
grep -Fx '. -delete /Groups/obsolete' mutations
if grep -E 'protected|builtin' mutations; then exit 1; fi

echo "Directory Services home aliases, invalid paths and account reuse"
echo '["/Users/Test Account","/Users/./Test Account"]' > homes
bash -euo pipefail "$accounts" check
echo '["/Users/Test Account","/Users/Other"]' > homes
rejects 'conflicting home directories' "$accounts" apply
echo '["/Users/../Other"]' > homes
rejects 'cannot read an absolute home directory' "$accounts" check
echo '["/Users/Other"]' > homes
rejects 'refusing to change the home directory' "$accounts" apply
echo 812 > uid
echo 999 > PrimaryGroupID
: > mutations
bash -euo pipefail "$accounts" apply 2> warnings
grep -F 'unexpected UID 812' warnings
grep -F 'unexpected GID 999' warnings
if grep -E 'alice|example|^home$' mutations; then exit 1; fi

echo "Homebrew validation, scoped cleanup and failure propagation"
echo 811 > uid
export HOMEBREW_BUNDLE_INSTALL_CLEANUP=1 HOMEBREW_BUNDLE_FORCE_INSTALL_CLEANUP=1
touch fail-list
rejects 'Brewfile validation failed' "$bundle" apply
test "$(cat calls)" = 'list --all'
rm fail-list
: > calls
bash -euo pipefail "$bundle" check
test "$(cat calls)" = 'list --all'
: > calls
bash -euo pipefail "$bundle" apply
diff -u - calls <<'EXPECTED'
list --all
install --no-upgrade --verbose
cleanup --cask --tap --force --zap
cleanup --cask --tap
EXPECTED
: > calls
touch fail-install
if bash -euo pipefail "$bundle" apply; then exit 1; fi
test "$(cat calls)" = $'list --all\ninstall --no-upgrade --verbose'
echo 0 > uid
rejects 'refusing to run Homebrew as root' "$bundle" apply
touch "$out"
