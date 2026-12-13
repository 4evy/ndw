import type { Option } from '../options';
import { bounds, exampleChoices, valueType } from '../examples';

// Supply concrete values where the catalog gives a placeholder or a boundary
const settings: Record<string, string> = {
  'accessibility.liveCaptions.language': '"en-US"',
  'accessibility.voiceControl.language': '"en_US"',
  'accessibility.voiceControl.microphone': '"BuiltInMicrophoneDevice"',
  'accessibility.readAndSpeak.speakSelectionOptions.keyboardShortcut': '2101',
  'accessibility.shortcut.features': '{ zoom = true; }',
  'accessibility.readAndSpeak.typingFeedback': '{ words = true; }',
  'desktopAndDock.dock.size': '48',
  'desktopAndDock.dock.magnification.size': '80',
  'desktopAndDock.dock.automaticallyHideAndShowTheDock.delay': '0.2',
  'desktopAndDock.dock.automaticallyHideAndShowTheDock.duration': '0.3',
  'general.dateAndTime.source': '"time.apple.com"',
  'general.dateAndTime.timeZone': '"Europe/Sofia"',
  'general.languageAndRegion.region': '"en_US"',
  'general.languageAndRegion.preferredLanguages': '[ "en-US" "bg-BG" ]',
  'keyboard.textInput.inputSources': '[ "com.apple.keylayout.ABC" ]',
  'keyboard.keyRepeatRate': '6',
  'keyboard.delayUntilRepeat': '30',
  'lockScreen.messageWhenLocked': '"Please return to the front desk."',
  'spotlight.searchResults': '{ calculator = true; tips = false; }',
  'wallpaper.photo.path': '"/Users/alice/Pictures/coast.jpg"',
  'wallpaper.photos.path': '"/Users/alice/Pictures/Wallpapers"',
  'wallpaper.photos.album': '"Favorites"',
  'wallpaper.color.name': '"Plum"'
};

const jobs: Record<string, string> = {
  command: '"/bin/date"',
  script: '"/bin/date"',
  config: '{ RunAtLoad = true; ProgramArguments = [ "/bin/date" ]; }',
  environment: '{ variables.LANG = "en_US.UTF-8"; }',
  'environment.variables': '{ LANG = "en_US.UTF-8"; }',
  'extra.config': 'lib.trivial.importJSON ./launchd-extra.json',
  'known.sources': '[ ./previous.plist ]',
  'launcher.name': '"Daily report"',
  'launcher.shell': '"/bin/zsh"',
  'on.remove.restore': './previous.plist',
  path: '[ pkgs.jq ]',
  'restart.triggers': '[ ./report.conf ]',
  AssociatedBundleIdentifiers: '"org.example.report"',
  BundleProgram: '"Contents/MacOS/report"',
  EnvironmentVariables: '{ LANG = "en_US.UTF-8"; }',
  ExitTimeOut: '30',
  GroupName: '"staff"',
  HardResourceLimits: '{ NumberOfFiles = 4096; }',
  HopefullyExitsFirst: '"true"',
  HopefullyExitsLast: '"true"',
  Label: '"org.example.report"',
  LaunchEvents:
    '{ "com.apple.iokit.matching".device.IOProviderClass = "IOUSBDevice"; }',
  LimitLoadFromHardware: '{ model = [ "Mac14,2" ]; }',
  LimitLoadFromHosts: '[ "studio" ]',
  LimitLoadToHardware: '{ model = [ "Mac14,2" ]; }',
  LimitLoadToHosts: '[ "studio" ]',
  LimitLoadToSessionType: '"Aqua"',
  MachServices: '{ "org.example.report" = true; }',
  Nice: '5',
  Program: '"/bin/date"',
  ProgramArguments: '[ "/bin/date" "+%F" ]',
  QueueDirectories: '[ "/Users/Shared/Queue" ]',
  RootDirectory: '"/"',
  Sockets: '{ Listener.SockPathName = "/var/run/report.sock"; }',
  SoftResourceLimits: '{ NumberOfFiles = 1024; }',
  StandardErrorPath: '"/var/log/report.err"',
  StandardInPath: '"/dev/null"',
  StandardOutPath: '"/var/log/report.log"',
  StartCalendarInterval: '{ Hour = 9; Minute = 30; }',
  StartInterval: '3600',
  ThrottleInterval: '15',
  TimeOut: '60',
  Umask: '18',
  UserName: '"alice"',
  WatchPaths: '[ "/Users/Shared/report.txt" ]',
  WorkingDirectory: '"/Users/Shared"',
  inetdCompatibility: '{ Wait = true; }',
  CPU: '120',
  Core: '0',
  Data: '268435456',
  FileSize: '10485760',
  MemoryLock: '65536',
  NumberOfFiles: '1024',
  NumberOfProcesses: '128',
  ResidentSetSize: '268435456',
  Stack: '8388608'
};

const samples: Record<string, string> = {
  'environment.files': '{ example.text = "Hello\\n"; }',
  'environment.files.<name>.known.hashes':
    '[ (lib.hashString "sha256" "Hello\\n") ]',
  'environment.files.<name>.source': './example.conf',
  'environment.files.<name>.target': '"example.conf"',
  'environment.files.<name>.text': '"Hello\\n"',
  'environment.outputs.install': '[ "man" "doc" ]',
  'environment.paths.link': '[ "/share" ]',
  'environment.profiles': '[ "$HOME/.nix-profile" ]',
  'environment.shells': '[ pkgs.zsh ]',
  'environment.system.packages': '[ pkgs.git pkgs.ripgrep ]',
  'homebrew.brews': '[ "ripgrep" "jq" ]',
  'homebrew.brews.*.args': '[ "HEAD" ]',
  'homebrew.brews.*.conflicts_with': '[ "grep" ]',
  'homebrew.brews.*.name': '"ripgrep"',
  'homebrew.brews.*.postinstall': '"rg --version"',
  'homebrew.brews.*.version_file': '"ripgrep.version"',
  'homebrew.cargo.packages': '[ "bat" ]',
  'homebrew.cargo.packages.*.name': '"bat"',
  'homebrew.cargo.packages.*.source': '"https://github.com/sharkdp/bat.git"',
  'homebrew.casks': '[ "firefox" ]',
  'homebrew.casks.*.name': '"firefox"',
  'homebrew.casks.*.args': '{ appdir = "~/Applications"; }',
  'homebrew.casks.*.postinstall': '"echo Firefox installed"',
  'homebrew.extra.config': '"brew \'jq\'"',
  'homebrew.go.packages': '[ "golang.org/x/tools/gopls" ]',
  'homebrew.krew.plugins': '[ "ctx" ]',
  'homebrew.mas.apps': '{ Xcode = 497799835; }',
  'homebrew.npm.packages': '[ "typescript" ]',
  'homebrew.on.activation.extra.env': '{ HOMEBREW_NO_ANALYTICS = "1"; }',
  'homebrew.on.activation.cleanup.types': '[ "formula" "cask" ]',
  'homebrew.prefix': '"/opt/homebrew"',
  'homebrew.taps': '[ "homebrew/services" ]',
  'homebrew.taps.*.clone_target': '"https://example.org/homebrew-tools.git"',
  'homebrew.taps.*.name': '"example/tools"',
  'homebrew.user': '"alice"',
  'homebrew.uv.tools': '[ "ruff" ]',
  'homebrew.uv.tools.*.name': '"ruff"',
  'homebrew.uv.tools.*.source': '"git+https://github.com/astral-sh/ruff.git"',
  'homebrew.uv.tools.*."with"': '[ "rich" ]',
  'homebrew.vscode': '[ "jnoortheen.nix-ide" ]',
  'launchd.agents':
    '{ example = { enable = true; script = "/bin/date"; config.RunAtLoad = true; }; }',
  'launchd.labelPrefix': '"org.example"',
  'launchd.stop.timeout': '60',
  'networking.fqdn': '"studio.home.arpa"',
  'networking.search': '[ "home.arpa" ]',
  'nixpkgs.config': '{ allowUnfree = true; }',
  'nixpkgs.overlays': '[ (final: prev: { myEditor = prev.vim; }) ]',
  'nixpkgs.pkgs': 'import inputs.nixpkgs { system = "aarch64-darwin"; }',
  'nixpkgs.source': 'inputs.nixpkgs',
  'programs.bash.history.control': '[ "ignoredups" ]',
  'programs.bash.history.file.path': '"$HOME/.bash_history"',
  'programs.bash.history.ignore': '[ "ls" "pwd" ]',
  'programs.bash.shell.options': '[ "histappend" "globstar" ]',
  'programs.nh.clean.interval':
    '{\n  Weekday = 1;\n  Hour = 4;\n  Minute = 30;\n}',
  'programs.nh.clean.keep.count': '10',
  'programs.nh.clean.keep.since': '"14d"',
  'programs.nh.darwinFlake': '"/Users/alice/dotfiles"',
  'programs.nh.flake': '"/Users/alice/dotfiles"',
  'programs.zsh.autosuggestion.highlight': '"fg=blue"',
  'programs.zsh.autosuggestion.strategy': '[ "history" "completion" ]',
  'programs.zsh.cdpath': '[ "$HOME/Developer" ]',
  'programs.zsh.dir.hashes': '{ dev = "$HOME/Developer"; }',
  'programs.zsh.dot.dir': '"$HOME/.config/zsh"',
  'programs.zsh.fast.syntax.highlighting.settings': '{ use_brackets = "1"; }',
  'programs.zsh.fast.syntax.highlighting.theme': '"default"',
  'programs.zsh.history.ignore.patterns': '[ "ls" "pwd" ]',
  'programs.zsh.history.substring.search.down.keys': '[ "^[[B" "^N" ]',
  'programs.zsh.history.substring.search.up.keys': '[ "^[[A" "^P" ]',
  'programs.zsh.oh.my.zsh.custom': '"$HOME/.oh-my-zsh/custom"',
  'programs.zsh.oh.my.zsh.plugins': '[ "git" "macos" ]',
  'programs.zsh.oh.my.zsh.theme': '"robbyrussell"',
  'programs.zsh.plugins':
    '[ { name = "hello"; src = ./plugins/hello; file = "hello.plugin.zsh"; } ]',
  'programs.zsh.plugins.*.file': '"hello.plugin.zsh"',
  'programs.zsh.plugins.*.functions': '[ "functions" ]',
  'programs.zsh.plugins.*.name': '"hello"',
  'programs.zsh.plugins.*.src': './plugins/hello',
  'programs.zsh.prezto.history.substring.globbing.flags': '"i"',
  'programs.zsh.prezto.pmodule.dirs': '[ "$HOME/.zprezto-contrib" ]',
  'programs.zsh.prezto.pmodules':
    '[ "environment" "editor" "history" "prompt" ]',
  'programs.zsh.promptInit': '"PROMPT=\'%~ %# \'"',
  'programs.zsh.set.options': '[ "AUTO_CD" "HIST_IGNORE_DUPS" ]',
  'programs.zsh.shell.global.aliases': '{ G = "| grep"; }',
  'programs.zsh.site.functions': '{ hello = "echo Hello"; }',
  'programs.zsh.syntax.highlighting.highlighters': '[ "brackets" ]',
  'programs.zsh.syntax.highlighting.patterns': '{ "sudo *" = "fg=yellow"; }',
  'programs.zsh.syntax.highlighting.styles': '{ command = "fg=green"; }',
  'programs.zsh.zsh.abbr.abbreviations': '{ gs = "git status"; }',
  'programs.zsh.zsh.abbr.global.abbreviations': '{ L = "| less"; }',
  'security.pam.services.sudo_local.text': '"# Local PAM rules"',
  'system.activation.checks': '"test -d /Applications"',
  'system.activation.functions': '"report() { echo ready; }"',
  'system.activation.steps': '{ report.text = "echo Ready"; }',
  'system.activation.steps.<name>.deps': '[ "users" ]',
  'system.activation.steps.<name>.history.<name>.legacy': '"echo \'[]\'"',
  'system.activation.steps.<name>.history.<name>.path': '"etc/manifest.json"',
  'system.defaults.".GlobalPreferences"."com.apple.sound.beep.sound"':
    '"/System/Library/Sounds/Glass.aiff"',
  'system.defaults.ActivityMonitor.IconType': '5',
  'system.defaults.ActivityMonitor.SortColumn': '"CPUUsage"',
  'system.defaults.ActivityMonitor.SortDirection': '0',
  'system.defaults.NSGlobalDomain.InitialKeyRepeat': '25',
  'system.defaults.NSGlobalDomain.KeyRepeat': '6',
  'system.defaults.NSGlobalDomain."com.apple.sound.beep.feedback"': '1',
  'system.defaults.NSGlobalDomain."com.apple.sound.beep.volume"': '0.5',
  'system.defaults.NSGlobalDomain."com.apple.trackpad.scaling"': '1.5',
  'system.defaults.NSGlobalDomain."com.apple.trackpad.trackpadCornerClickBehavior"':
    '1',
  'system.defaults.WindowManager.TiledWindowSpacing': '8',
  'system.defaults.WindowManager.TilingHotzoneDelay': '0.3',
  'system.defaults.dock.largesize': '80',
  'system.defaults.dock.persistent-apps.*.app': '"/Applications/Safari.app"',
  'system.defaults.dock.persistent-apps.*.file': '"/Users/alice/Notes.txt"',
  'system.defaults.dock.persistent-apps.*.folder': '"/Users/alice/Documents"',
  'system.defaults.dock.persistent-apps.*.spacer': '{ small = true; }',
  'system.defaults.dock.persistent-others.*.file': '"/Users/alice/Notes.txt"',
  'system.defaults.dock.persistent-others.*.folder': '"/Users/alice/Downloads"',
  'system.defaults.dock.persistent-others.*.folder.path':
    '"/Users/alice/Downloads"',
  'system.defaults.dock.tilesize': '48',
  'system.defaults.finder.FXDefaultSearchScope': '"SCcf"',
  'system.defaults.finder.FXPreferredViewStyle': '"Nlsv"',
  'system.defaults.finder.NewWindowTargetPath':
    '"file:///Users/alice/Documents/"',
  'system.defaults.loginwindow.LoginwindowText': '"Welcome"',
  'system.defaults.loginwindow.autoLoginUser': '"alice"',
  'system.defaults.screencapture.location': '"~/Pictures"',
  'system.defaults.screencapture.type': '"png"',
  'system.defaults.screensaver.askForPasswordDelay': '0',
  'system.defaults.smb.NetBIOSName': '"STUDIO"',
  'system.defaults.smb.ServerDescription': '"Studio Mac"',
  'system.defaults.universalaccess.hoverTextFontSize': '24',
  'system.defaults.universalaccess.hoverTypingFontSize': '24',
  'system.defaults.universalaccess.keyboardAccessFocusRingTimeout': '5',
  'system.defaults.universalaccess.slowKeyDelay': '300',
  'system.primary.user': '"alice"',
  'system.label': '"studio"',
  'system.settings.ignoreWarnings':
    '[ "applications.systemSettings.appearance.textHighlightColor" ]',
  'users.groups': '{ design = { gid = 550; members = [ "alice" ]; }; }',
  'users.groups.<name>.description': '"Design team"',
  'users.groups.<name>.gid': '550',
  'users.groups.<name>.members': '[ "alice" ]',
  'users.groups.<name>.name': '"design"',
  'users.knownGroups': '[ "design" ]',
  'users.knownUsers': '[ "alice" ]',
  'users.users': '{ alice = { uid = 550; home = "/Users/alice"; }; }',
  'users.users.<name>.gid': '20',
  'users.users.<name>.home': '"/Users/alice"',
  'users.users.<name>.name': '"alice"',
  'users.users.<name>.uid': '550'
};

// Resolve aliases before looking up samples, including repeated submodules
export function withExamples(options: Option[]) {
  const index = new Map(options.map((o) => [o.name, o]));
  return options.map((option) => {
    const target = option.description?.match(
      /^Alias of \{option\}`([^`]+)`/
    )?.[1];
    // A submodule alias can name a sibling in the same job or file
    const parent = option.name.slice(0, option.name.lastIndexOf('.') + 1);
    const alias = target
      ? index.get(target) ?? index.get(parent + target)
      : undefined;
    const name = (alias?.name ?? option.name)
      .replace('environment.etc.', 'environment.files.')
      .replace('.knownSha256Hashes', '.known.hashes')
      .replace('homebrew.cargoPackages.', 'homebrew.cargo.packages.')
      .replace('homebrew.onActivation.', 'homebrew.on.activation.')
      .replace('launchd.daemons', 'launchd.agents')
      .replace('launchd.user.agents', 'launchd.agents')
      .replace('.serviceConfig', '.config');
    const source = index.get(name) ?? option;
    return {
      ...option,
      default: alias ? alias.default : option.default,
      description: alias?.description
        ? [alias.description, option.description].join('\n\n')
        : option.description,
      example: exampleFor(source, index)
    };
  });
}

function exampleFor(option: Option, index: Map<string, Option>): string | null {
  const { name, example, readOnly } = option;
  if (readOnly) return null;
  const setting = name
    .replace(/^system.settings.applications.systemSettings\./, '')
    .replace('spaces.<name>.', '');
  const job = name
    .replace(/^launchd\.agents\.<name>\./, '')
    .replace(/^config\./, '')
    .replace(/^(Hard|Soft)ResourceLimits\./, '');
  const curated = samples[name] ?? settings[setting] ?? jobs[job];
  if (curated) return curated;
  if (name.includes('.wallpaper.spaces.<name>.')) {
    const parent = index.get(name.replace('spaces.<name>.', ''));
    if (parent) return exampleFor(parent, index);
  }
  if (example === '"/path/to/snapshot"')
    return './' + setting.split('.').slice(-2).join('-');
  if (setting.endsWith('.modifiers') && setting.includes('hotCorners'))
    return '{ option = true; }';
  const range = bounds(option);
  if (range) {
    const middle = (range.min + range.max) / 2;
    return String(
      range.integer ? Math.round(middle) : Number(middle.toFixed(3))
    );
  }
  if (example) return example.trimEnd();
  const choices = exampleChoices(option);
  if (choices.length)
    return choices.find((value) => value !== option.default) ?? choices[0];
  const type = valueType(option);
  if (type.startsWith('value ')) return type.split(' ')[1];
  if (name.endsWith('.shell.aliases')) return '{ ll = "ls -lah"; }';
  if (name.endsWith('.variables')) return '{ EDITOR = "vim"; }';
  if (name.endsWith('.runtimeInputs')) return '[ pkgs.jq ]';
  if (name.endsWith('.revision')) return '"abc1234"';
  if (name.endsWith('-corner')) return '2';
  if (name.endsWith('-modifier')) return '524288';
  if (name.startsWith('networking.applicationFirewall.'))
    return '[ "/Applications/Example.app" ]';
  if (type.startsWith('strings concatenated')) {
    if (name.startsWith('system.')) return '"echo Ready"';
    if (name.includes('logout')) return '"echo Goodbye"';
    return '"export EDITOR=vim"';
  }
  return option.default;
}
