import { base } from '$app/paths';
import starter from '../../examples/flake/flake.nix?raw';
import shortcuts from '../../examples/shortcuts.nix?raw';
import yabaiDesktop from '../../examples/yabai/default.nix?raw';
import yabaiLaptop from '../../examples/yabai/laptop.nix?raw';
import yabaiRules from '../../examples/yabai/rules.nix?raw';
import yabaiSignals from '../../examples/yabai/signals.nix?raw';
import yabaiSpaces from '../../examples/yabai/spaces.nix?raw';
import yabaiWorkstation from '../../examples/yabai/workstation.nix?raw';
import yabaiModule from '../../examples/yabai/yabai.nix?raw';

export const repo = 'https://redirect.github.com/4evy/ndw';
const yabaiRepo = 'https://redirect.github.com/asmvik/yabai/blob/';
const yabaiSource = yabaiRepo + 'v7.1.25/';
const yabaiRevision = 'b96339d1f8c2bbb45387154da830e96c987a116c';
const homeManager =
  'https://redirect.github.com/nix-community/home-manager/commit/';
const shellRevision = 'e07373d2912055ee814b53067971ab098ac153d6';

export type Code = { title: string; code: string; excerpt?: string };
export type Section = {
  title: string;
  body: (string | Code)[];
};
export type Article = {
  slug: string;
  source: string;
  title: string;
  summary: string;
  sections: Section[];
};

export const groups = [
  { title: 'Getting started', slugs: ['', 'quick-start', 'migration'] },
  {
    title: 'Configuration',
    slugs: [
      'modules',
      'writing-modules',
      'yabai',
      'packages',
      'files',
      'homebrew',
      'shells',
      'settings',
      'networking',
      'launchd',
      'activation'
    ]
  },
  { title: 'Reference', slugs: ['cli', 'options', 'catalog', 'library'] }
];

const flake = { title: 'flake.nix', code: starter.trimEnd() };

const terminal = (code: string) => ({ title: 'Terminal', code });
const repl = (code: string) => ({ title: 'Nix REPL', code });
const config = (code: string) => ({ title: 'configuration.nix', code });

// Keep the excerpt and the file readers copy in sync
function example(title: string, source: string, start: string, end: string): Code {
  const code = source.trimEnd();
  const lines = code.split('\n');
  const first = lines.findIndex((line) => line.trimStart().startsWith(start));
  const last = lines.findIndex((line, i) => i > first && line.startsWith(end));
  if (first < 0 || last < 0) throw new Error(`Missing excerpt in ${title}`);
  const indent = lines[first].length - lines[first].trimStart().length;
  const excerpt = lines.slice(first, last + 1).map((line) => line.slice(indent));
  return { title, code, excerpt: excerpt.join('\n') };
}

export const samples = {
  Homebrew: config(`{
  homebrew = {
    enable = true;
    brews = [ "tree" ];
    casks = [ "firefox" ];
  };
}`),
  Zsh: config(`{
  programs.zsh = {
    enable = true;
    autocd = true;
    shellAliases.ll = "ls -lah";
  };
}`),
  Packages: config(`{ pkgs, ... }:
{
  environment.system.packages = [
    pkgs.jq
    pkgs.ripgrep
  ];
}`)
};

const section = (title: string, ...body: Section['body']) => ({ title, body });
export const anchor = (title: string) =>
  title
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/-$/, '');

export const articles: Article[] = [
  {
    slug: '',
    source: 'flake.nix',
    title: 'Introduction',
    summary:
      'Manage packages, shells, and macOS settings in one flake with ndw, ' +
        'a fork of nix-darwin for Apple silicon.',
    sections: [
      section(
        'How it works',
        'A flake describes the system you want. Run `darwin check` to find ' +
          'conflicts on your Mac, then `darwin switch` to build and activate ' +
          'a new generation. If a change causes problems, [reactivate an ' +
          'earlier generation](activation/#roll-back).'
      ),
      section(
        'Your first configuration',
        'Save the following flake as `flake.nix`, replacing ' +
          '`your-username` with the short name from `id -un`.',
        flake,
        'From the directory that contains `flake.nix`, run the first ' +
          'switch.',
        terminal('nix run github:4evy/ndw -- switch --flake .#mac')
      ),
      section(
        'Customize your Mac',
        '[Split your configuration into files](modules/) to share packages ' +
          'across Macs, or [write a module](writing-modules/) to control ' +
          'several settings with a single switch. To look up a preference by ' +
          'its name in macOS, search the [settings catalog](catalog/).'
      ),
      section(
        'Requirements',
        'You need an Apple silicon Mac (`aarch64-darwin`) running macOS 27 ' +
          '(Golden Gate) or later, Nix with flakes enabled, and an account ' +
          'that can use `sudo`.'
      ),
      section(
        'Project origins',
        'ndw builds on nix-darwin and uses Home Manager’s option names for ' +
          '[Bash and Zsh](shells/). The settings catalog and its engine come ' +
          'from SushyDev’s nix-plist-manager.'
      )
    ]
  },
  {
    slug: 'quick-start',
    source: 'README.md',
    title: 'Quick start',
    summary:
      'Set up a flake, check it on your Mac, and switch to your first ' +
        'generation.',
    sections: [
      section(
        'Before you start',
        'On an Apple silicon Mac, install Nix with flakes enabled. Use an ' +
          'account with `sudo` access for activation.',
        'Check that the first two commands report macOS 27 or later and ' +
          '`arm64`. The last command prints the account name you’ll use in ' +
          'your flake.',
        terminal('sw_vers -productVersion\nuname -m\nid -un')
      ),
      section(
        'Create a flake',
        'In an empty directory, create `flake.nix` from the template.',
        terminal('nix flake init -t github:4evy/ndw'),
        'In the generated file, replace ' +
          '`your-username` with the output of `id -un`. Use `#mac` in ' +
          'commands to select `darwin.configurations.mac`.',
        flake,
        'If you use Git, track `flake.nix` and any files it imports so Nix ' +
          'can read them.'
      ),
      section(
        'Check the configuration',
        'In the flake directory, run `check` to build the configuration ' +
          'and check for conflicts on this Mac. Your current generation ' +
          'stays active.',
        terminal('nix run github:4evy/ndw -- check --flake .#mac')
      ),
      section(
        'Activate your Mac',
        'Once the checks pass, run `switch` to apply the configuration. ' +
          'Enter your password if `sudo` prompts you.',
        terminal('nix run github:4evy/ndw -- switch --flake .#mac')
      ),
      section(
        'Apply changes',
        'Open a new shell to use the installed `darwin` command. After ' +
          'editing your flake, run the next command in the same directory.',
        terminal('darwin switch --flake .#mac'),
        'As your configuration grows, [move related settings into ' +
          'files](../modules/) or [create your own ' +
          'options](../writing-modules/).'
      ),
      section(
        'Manage Determinate Nix',
        'Before enabling this module, use the Determinate Nix installer to ' +
          'create the APFS volume, Keychain credentials, and build users. ' +
          'Then add this module to let ndw manage the Nix runtime, Nixd, and ' +
          'their launchd services.',
        config('{ determinateNix.enable = true; }'),
        'While ndw manages Nix, use your flake for upgrades and avoid ' +
          'installer repairs. Each generation keeps its own runtime. ' +
          'Disabling the module restores the installer’s services and ' +
          'runtime. To return to a pinned runtime, reactivate the ' +
          'generation that used it.',
        'If you override `determinateNix.package`, choose a compatible ' +
          '`determinateNix.daemon.package`. The early boot executable ' +
          'must be signed by Determinate and use only macOS libraries. ' +
          'Activation checks the running Nixd before committing the profile.'
      ),
      section(
        'Configure Nix and Nixd',
        'Use `determinateNix.customSettings` for `nix.custom.conf`. ' +
          'ndw joins list items with spaces, skips `null`, and writes ' +
          'an empty value for `[]`. Nixd controls certificates, ' +
          'credentials, upgrades, and external builders.',
        'Use `determinateNix.determinateNixd` for ' +
          '[Nixd’s JSON settings](https://docs.determinate.systems/determinate-nix/determinate-nixd/). ' +
          'Omit settings to keep Nixd’s defaults. This example turns ' +
          'off crash reporting and caps concurrent local builds.',
        config(`{
  determinateNix = {
    enable = true;
    customSettings.max-jobs = 2;
    determinateNixd.telemetry.sentry.endpoint = null;
  };
}`),
        'Both files and `determinateNix.envVars` are public in the Nix ' +
          'store. Keep access tokens in private user configuration. Use ' +
          'quoted absolute paths outside the store for SSH identities, ' +
          'signing keys, and netrc files.',
        'Every account on the Mac can read the combined netrc file that ' +
          'Nixd creates from `authentication.additionalNetrcSources`. ' +
          'Use only shared credentials and keep entries unique across files.',
        'To pin a command-line shortcut to a flake input, set ' +
          '`determinateNix.registry.ndw.flake = inputs.ndw;` inside ' +
          'your flake’s module. Check the system entry with ' +
          '`nix registry list`. To manage Nixd completions yourself, set ' +
          '`determinateNix.shellCompletions.enable = false;`.'
      ),
      section(
        'Choose a build machine',
        'To send builds to another Mac, enable distributed builds and ' +
          'list the machines. The daemon needs noninteractive SSH access ' +
          'and a trusted host key for each destination.',
        config(`{
  determinateNix = {
    enable = true;
    distributedBuilds = true;
    buildMachines = [
      {
        hostName = "builder.example.org";
        sshUser = "builder";
        system = "aarch64-darwin";
        maxJobs = 2;
      }
    ];
  };
}`),
        'For Linux builds on your Mac, sign in to FlakeHub to use ' +
          '[Native Linux Builder](https://docs.determinate.systems/determinate-nix/native-linux-builder/). ' +
          'Adjust its resources under `determinateNix.determinateNixd.builder`.',
        'For a configurable local VM, set ' +
          '`determinateNix.nixosVmBasedLinuxBuilder.enable = true;`. ' +
          'ndw disables the native builder, configures distributed builds, ' +
          'and starts the VM through launchd. The VM keeps its disk and ' +
          'SSH identity in its working directory. Set `ephemeral = true;` ' +
          'to start with a fresh disk each time and keep the identity.'
      )
    ]
  },
  {
    slug: 'migration',
    source: 'modules/aliases/default.nix',
    title: 'Migration',
    summary:
      'Move a nix-darwin configuration to ndw while keeping your flake ' +
        'outputs.',
    sections: [
      section(
        'Change the input',
        'Change the URL of your nix-darwin input. Keep the name your ' +
          'output function already uses, such as `darwin`.',
        { title: 'flake.nix', code: 'inputs.darwin.url = "github:4evy/ndw";' },
        'Existing calls to `lib.darwinSystem` and references to ' +
          '`darwinConfigurations` still work, as does the `darwin-rebuild` ' +
          'command.'
      ),
      section(
        'Review your modules',
        'Check that the target Mac runs macOS 27 or later on Apple ' +
          'silicon. Compare your services with the [options ' +
          'reference](../options/) and remove unsupported definitions. ' +
          'Imported modules can read `system.stateVersion`, but changing it ' +
          'leaves ndw’s defaults intact.',
        'For new code, use `system.primary.user` and ' +
          '`environment.system.packages`. The older spellings ' +
          '`system.primaryUser` and `environment.systemPackages` remain ' +
          'aliases. ndw runs launch agents for the primary user.',
        'If you manage Nix through ndw, [configure Determinate ' +
          'Nix](../quick-start/#manage-determinate-nix). Otherwise leave ' +
          '`nix.enable` unset.'
      ),
      section(
        'Review activation hooks',
        'A switch runs the legacy `preActivation`, `users`, ' +
          '`applications`, and `postActivation` hooks as root. Checks and ' +
          'boot recovery skip them. For new commands, [declare an activation ' +
          'step](../activation/#write-an-activation-step).'
      ),
      section(
        'Validate the result',
        'Run the checks on the target Mac before you switch. Replace `mac` ' +
          'with your existing configuration name.',
        terminal('nix run github:4evy/ndw -- check --flake .#mac')
      )
    ]
  },
  {
    slug: 'modules',
    source: 'modules/default.nix',
    title: 'Modules',
    summary:
      'Share a package list across Macs while keeping each Mac’s account ' +
        'settings separate.',
    sections: [
      section(
        'Import a file',
        'A module can be a set of options in a file. To declare new ' +
          'options of your own, see [Writing modules](../writing-modules/).',
        'In the [quick start flake](../quick-start/), replace the inline ' +
          '`modules` list with a path to a file beside `flake.nix`.',
        { title: 'flake.nix', code: 'modules = [ ./configuration.nix ];' },
        'Move the account and shell settings into `configuration.nix`. ' +
          'Substitute the name from `id -un` for `your-username`.',
        config(`{
  system.primary.user = "your-username";
  programs.zsh.enable = true;
}`)
      ),
      section(
        'Use module arguments',
        'To install ripgrep, create `packages.nix` beside ' +
          '`configuration.nix`. This module is a function that takes the ' +
          'configured package set as `pkgs`. The `...` lets ndw pass other ' +
          'arguments the function doesn’t use.',
        {
          title: 'packages.nix',
          code: `{ pkgs, ... }:
{
  environment.system.packages = [ pkgs.ripgrep ];
}`
        },
        'Import `packages.nix` from `configuration.nix`. Nix resolves each ' +
          'path relative to the file that contains it, so you can also list ' +
          'both files in the flake’s `modules`.',
        config(`{
  imports = [ ./packages.nix ];
  system.primary.user = "your-username";
  programs.zsh.enable = true;
}`),
        'If you use Git, track both files before checking the combined ' +
          'configuration from the flake directory.',
        terminal('darwin check --flake .#mac')
      ),
      section(
        'Share configuration',
        'Keep `packages.nix` and use the following flake to share it ' +
          'between a laptop and a desktop. Each call to `mkMac` evaluates ' +
          'the same package list with a different account. Replace `alice` ' +
          'and `sam` with the account names on those Macs.',
        {
          title: 'flake.nix',
          code: `{
  inputs.ndw.url = "github:4evy/ndw";

  outputs = inputs:
    let
      mkMac = user: inputs.ndw.lib.darwin.system {
        modules = [
          ./packages.nix
          {
            system.primary.user = user;
            programs.zsh.enable = true;
          }
        ];
      };
    in
    {
      darwin.configurations = {
        laptop = mkMac "alice";
        desktop = mkMac "sam";
      };
    };
}`
        },
        'You can build either configuration on one Mac. Run `check` on the ' +
          'target Mac so it inspects the right accounts and files.',
        terminal('darwin build --flake .#desktop\ndarwin check --flake .#laptop')
      ),
      section(
        'Combine definitions',
        'The option type determines how Nix combines values. Two modules ' +
          'can each add packages to `environment.system.packages`, but ' +
          'different values for `system.primary.user` conflict at the same ' +
          'priority.',
        'Wrap a shared value in `lib.modules.mkDefault` so a host can ' +
          'override it. To order list entries, use `lib.modules.mkBefore` ' +
          'or `lib.modules.mkAfter`. ' +
          'Moving a file to the end of `imports` leaves its priority ' +
          'unchanged.',
        'To let each Mac opt into a group of settings, [declare an enable ' +
          'option](../writing-modules/).'
      )
    ]
  },
  {
    slug: 'writing-modules',
    source: 'docs/examples/shortcuts.nix',
    title: 'Writing modules',
    summary:
      'A module can group related settings in one file. If you want to ' +
        'turn them on or off together, give the module an enable option.',
    sections: [
      section(
        'Group two settings',
        'Here’s a module with two shell shortcuts. `ll` lists files, ' +
          'including hidden ones, and `up` moves up one directory.',
        {
          title: 'shortcuts.nix',
          code: `{
  environment.shell.aliases = {
    ll = "ls -lah";
    up = "cd ..";
  };
}`
        },
        'Every Mac that [imports this file](../modules/#import-a-file) ' +
          'gets both shortcuts. If that’s what you need, the module is ' +
          'complete.'
      ),
      section(
        'Add an enable option',
        'To use the same file on several Macs but enable the shortcuts ' +
          'on only one of them, add a switch. Save this version as ' +
          '`shortcuts.nix` beside `flake.nix`.',
        { title: 'shortcuts.nix', code: shortcuts.trimEnd() },
        'ndw supplies two [module arguments](' +
          '../modules/#use-module-arguments). `lib` provides helpers ' +
          'such as `mkIf`. `config` holds the settings from all your ' +
          'modules. You can choose your own prefix for options like ' +
          '`my.shortcuts.enable`.'
      ),
      section(
        'Enable the shortcuts',
        'In the [quick start flake](../quick-start/), add ' +
          '`./shortcuts.nix` to the `modules` list and set ' +
          '`my.shortcuts.enable` alongside the existing settings. ' +
          'Keep your account name in place of `your-username`.',
        {
          title: 'flake.nix',
          code: `modules = [
  ./shortcuts.nix
  {
    system.primary.user = "your-username";
    programs.zsh.enable = true;
    my.shortcuts.enable = true;
  }
];`
        },
        'If you already use `configuration.nix`, you can make both ' +
          'changes there instead. Add `./shortcuts.nix` to `imports` ' +
          'and set `my.shortcuts.enable = true;` at the top level.'
      ),
      section(
        'Check the result',
        'If you use Git, track `shortcuts.nix` so Nix can read it. ' +
          'Start an interactive Nix session in your flake directory.',
        terminal('nix repl'),
        'At the prompt, load the flake with `:lf .` and give your ' +
          'configuration a short name. Enter each line separately.',
        repl(`:lf .
mac = darwin.configurations.mac
mac.options.my.shortcuts.enable.default  /* false */
mac.config.my.shortcuts.enable           /* true */
:p mac.config.environment.shell.aliases`),
        'The option defaults to `false`, but your Mac sets it to `true`. ' +
          '`:p` prints the whole set, including `ll` and `up`.',
        'Remove the enable line and save the file. Reload the flake ' +
          'with `:r`. Reloading clears names you defined at the prompt, ' +
          'so define `mac` again.',
        repl(`:r
mac = darwin.configurations.mac
mac.config.my.shortcuts.enable           /* false */
:p mac.config.environment.shell.aliases
:q`),
        'With the quick start flake, the aliases are now `{ }`. ' +
          'Aliases from other modules stay in place. `:q` exits the REPL.',
        'To use the shortcuts, restore the enable line, ' +
          '[check and switch](../cli/#check-and-switch), then open ' +
          'a new shell.'
      ),
      section(
        'Adapt the module',
        'The same pattern works for [packages](../packages/), ' +
          '[files](../files/) and [macOS settings](../settings/). ' +
          'Put the settings that belong together inside `lib.modules.mkIf`. ' +
          'Keep the option declaration outside it so every Mac can ' +
          'set the option.',
        'In [Advanced modules](../yabai/), you’ll combine settings from ' +
          'several files into one startup script for the yabai window manager.'
      )
    ]
  },
  {
    slug: 'yabai',
    source: 'docs/examples/yabai',
    title: 'Advanced modules',
    summary:
      'Use the Nix REPL to see how modules check values, combine lists ' +
        'and handle overrides. The example builds a startup script for ' +
        'yabai, a macOS window manager.',
    sections: [
      section(
        'Start with the settings',
        'How does `windowGap = 12;` become a command that runs each ' +
          'time you log in? You can trace the setting all the way to ' +
          'the generated script without starting yabai. If you’re new ' +
          'to modules, try [two shell shortcuts](../writing-modules/) first.',
        'In the [quick start flake](../quick-start/), replace the ' +
          '`modules` list with a reference to `configuration.nix`.',
        { title: 'flake.nix', code: 'modules = [ ./configuration.nix ];' },
        'Save `configuration.nix` and `yabai.nix` beside `flake.nix`. ' +
          'Replace `your-username` with the output of `id -un`.',
        config(`{
  imports = [ ./yabai.nix ];
  system.primary.user = "your-username";
  programs.zsh.enable = true;

  my.yabai = {
    enable = true;
    windowGap = 12;
  };
}`)
      ),
      section(
        'Generate a startup script',
        'yabai [starts listening for messages](' + yabaiSource +
          'src/yabai.c#L344-L348) before it [runs its startup script](' +
          yabaiSource + 'src/misc/helpers.h#L463-L488). That means ' +
          'the script can use `yabai -m` just as you would in a terminal.',
        'Open the full file to see where the module declares your ' +
          '`my.yabai` options and sets up the [launch agent](../launchd/). ' +
          'Copy the full file to follow along.',
        example('yabai.nix', yabaiModule, '# Set defaults', "  '';"),
        '`cfg` stands for `config.my.yabai`. Nix turns `cfg.windowGap` ' +
          'into text with `lib.toString`. The last two lines leave room for ' +
          'other modules to add commands and programs.'
      ),
      section(
        'Trace an option in the REPL',
        'Track the new files if you use Git. Start an interactive ' +
          'session in your flake directory. Enter each line separately. ' +
          '`:lf .` loads the flake in the current directory.',
        terminal('nix repl'),
        repl(`:lf .
mac = darwin.configurations.mac
lib = mac.lib
opt = mac.options.my.yabai.windowGap
cfg = mac.config.my.yabai
files = lib.lists.map lib.filesystem.baseNameOf
files opt.declarations           /* [ "yabai.nix" ] */
files opt.files                  /* [ "configuration.nix" ] */
opt.default                      /* 8 */
cfg.windowGap                    /* 12 */`),
        '`declarations` points to the file that defines the option. ' +
          '`files` shows where you set it. To see which values you ' +
          'can use, try the type check directly.',
        repl(`:t cfg.windowGap
lib.lists.map opt.type.check [ 0 12 (-1) "12" ]
:p mac.options.my.yabai.layout.type.description
cfg.layout
:p cfg.messages`),
        '`:t` tells you the gap is an integer. The option restricts ' +
          'it further. Expect `[ true true false false ]` because a gap ' +
          'can be zero, but a negative number or a string fails the check. ' +
          'The default [layout](' + yabaiSource + 'doc/yabai.asciidoc) ' +
          'is `"bsp"`, which tiles windows. The message list is still empty.'
      ),
      section(
        'Inspect the build',
        'Stay in the REPL. `:b` builds the system without activating it. ' +
          '`:p` prints the arguments the agent passes to yabai.',
        repl(`:b mac.system
args = mac.config.launchd.agents.yabai.config.ProgramArguments
:p args
rc = lib.lists.elemAt args 2
:p lib.trivial.readFile rc
:q`),
        'The list contains the executable, `--config` and the script path. ' +
          'Nix counts from zero, so item `2` is the script. Look for ' +
          '`-m config layout bsp` and `-m config window_gap 12`. Passing ' +
          'the path bypasses `~/.yabairc` and `~/.config/yabai/yabairc`.',
        'Back in your shell, use `darwin build` to link the build to ' +
          '`result`. Before your first switch, substitute ' +
          '`nix run github:4evy/ndw --` for `darwin`.',
        terminal(`darwin build --flake .#mac
./result/sw/bin/yabai --version
plutil -p result/launchd/agents/org.nixos.yabai.plist`),
        'In the property list, ndw puts a launcher before the three ' +
          'arguments you saw in the REPL. You can also read the script ' +
          'from your shell with the same expression.',
        terminal(`rc=$(nix eval --raw .#darwin.configurations.mac --apply '
  mac: mac.lib.lists.elemAt
    mac.config.launchd.agents.yabai.config.ProgramArguments 2
')
cat "$rc"`),
        'When you change the gap, the script gets a new store ' +
          'path, which changes the plist. That tells ndw to reload ' +
          'the agent on the next switch.'
      ),
      section(
        'Add a setting',
        'Try adding a boolean for [mouse_follows_focus](' + yabaiSource +
          'src/message.c#L1181-L1191). It moves the pointer to the ' +
          'focused window. Declare it beside `windowGap` in ' +
          '`options.my.yabai`.',
        {
          title: 'yabai.nix',
          code: `mouseFollowsFocus = lib.options.mkEnableOption
  "moving the pointer to the focused window";`
        },
        'Add this line after the gap command in `yabairc`. ' +
          'yabai expects `on` or `off`. Calling `lib.toString` on a ' +
          'boolean would give you `"1"` or an empty string.',
        {
          title: 'yabai.nix',
          code:
            '${yabai} -m config mouse_follows_focus ' +
            '${if cfg.mouseFollowsFocus then "on" else "off"}'
        },
        'Set `my.yabai.mouseFollowsFocus = true;` in `configuration.nix`. ' +
          '[Rebuild and read the script](#inspect-the-build). ' +
          'You should see `mouse_follows_focus on`.'
      ),
      section(
        'Split the module by feature',
        'Now give an editor and Safari separate desktops, called Spaces ' +
          'in macOS. Stack the Safari windows, send local previews to ' +
          'the editor’s Space and adjust the padding when a display ' +
          'connects.',
        'Save the next four files beside `yabai.nix` or get them from ' +
          'the [example directory](' + repo +
          '/tree/HEAD/docs/examples/yabai). ' +
          '`workstation.nix` imports the other three and sets their options.',
        example('workstation.nix', yabaiWorkstation, 'spaces = {', '    };'),
        'Use names for settings you want to override individually, ' +
          'like `spaces.reading.index`. Use a list when order matters, ' +
          'like the rules that decide where to put a window.'
      ),
      section(
        'Check each Space',
        '`types.attrsOf space` gives each name its own submodule. ' +
          'Both `code` and `reading` need an index, but either can ' +
          'inherit the global layout and gap.',
        example('spaces.nix', yabaiSpaces, 'options = {', '    };'),
        'The module labels the second desktop `ndw-reading`, then ' +
          'sends `layout stack` and `window_gap 0` to that label. ' +
          'It creates no new desktops.'
      ),
      section(
        'Preserve rule order',
        'A Safari window titled “Local Preview” matches two rules. ' +
          '`browser` sends Safari to `reading`. The later `local-preview` ' +
          '[overrides the destination](' + yabaiSource +
          'src/rule.c#L63-L102) with `code`.',
        example(
          'rules.nix',
          yabaiRules,
          'add =',
          '    ++ lib.lists.optional (r.manage'
        ),
        'Each rule becomes one list of arguments. In `yabai.nix`, ' +
          '`lib.strings.escapeShellArgs` keeps the pattern ' +
          '`^(Calculator|System Settings)$` intact until ' +
          '[yabai interprets it](' + yabaiSource +
          'src/message.c#L2637-L2658) as a regular expression.',
        'Rules normally affect new windows. Set `my.yabai.applyToExisting` ' +
          'to `true` to apply them to open windows at startup. This can ' +
          'move windows you’ve already arranged.'
      ),
      section(
        'Run a hook on several events',
        'The padding hook handles three events with one Bash program. ' +
          '`writeShellApplication` puts yabai and `jq` on its search ' +
          'path. Each signal gets the [path to the program](' +
          yabaiSource + 'src/event_signal.c#L79-L93) as its action.',
        example(
          'signals.nix',
          yabaiSignals,
          '# Reusing a label',
          '    ]) (lib.lists.unique h.events);'
        ),
        'The padding hook also runs at login. The Space hook waits ' +
          'for `space_changed` because it needs `$YABAI_SPACE_INDEX` ' +
          'from the event. Keep secrets out of hook text. Anyone who ' +
          'can read the Nix store can read the script.'
      ),
      section(
        'Inspect the merged commands',
        'Add `./workstation.nix` to `configuration.nix`. Track all four ' +
          'files if you use Git, then start `nix repl` again.',
        config('imports = [ ./yabai.nix ./workstation.nix ];'),
        repl(`:lf .
mac = darwin.configurations.mac
lib = mac.lib
cfg = mac.config.my.yabai
defs = mac.options.my.yabai.messages.definitionsWithLocations
lib.lists.map (d: lib.filesystem.baseNameOf d.file) defs
lib.lists.map (d: lib.lists.length d.value) defs`),
        'You should see `spaces.nix`, `rules.nix` and `signals.nix`, ' +
          'in that order. Each contributes four messages. ' +
          '`lib.modules.mkBefore` puts labels first because yabai [looks up ' +
          'destinations when it registers rules](' + yabaiSource +
          'src/message.c#L2691-L2706). `lib.modules.mkAfter` puts signals ' +
          'last.',
        repl(`:p lib.lists.take 4 cfg.messages
preview = lib.lists.elemAt cfg.messages 6
:p preview
:p lib.strings.escapeShellArgs preview
lib.lists.map (args: lib.lists.elemAt args 2) (lib.lists.drop 8 cfg.messages)
lib.lists.length cfg.startupPrograms  /* 1 */`),
        'The first four commands label two Spaces and configure ' +
          '`reading`. Compare the Safari exception at index `6` with ' +
          'its shell form. The quotes around `\'title=^Local Preview\'` ' +
          'keep the title in one argument.',
        'The last four labels belong to three padding events and one ' +
          'Space event. Only the padding program runs at startup.'
      ),
      section(
        'Catch a conflict before building',
        'Keep the REPL open. What happens if two Spaces use the same ' +
          'index? Use `extendModules` to try the change in memory.',
        repl(`extra = { my.yabai.spaces.extra.index = 2; }
bad = mac.extendModules { modules = [ extra ]; }
bad.config.my.yabai.spaces.extra.index  /* 2 */
failed = lib.lists.filter (a: !a.assertion) bad.config.assertions
lib.lists.map (a: a.message) failed
bad.system.drvPath`),
        'Reading the index succeeds. The number `2` passes its type ' +
          'check. Only the assertion sees that `reading` already uses ' +
          'it. Evaluating the system fails with “Give each my.yabai.spaces ' +
          'entry a different Mission Control index”. Your original `mac` ' +
          'still works.'
      ),
      section(
        'Try a second Mac',
        'Save `laptop.nix` beside `workstation.nix`. In the same REPL, ' +
          'try a configuration for a laptop with three desktops. The ' +
          'Mail and Safari rules both target `ndw-reading`.',
        { title: 'laptop.nix', code: yabaiLaptop.trimEnd() },
        repl(`laptop = mac.extendModules { modules = [ ./laptop.nix ]; }
:p cfg.spaces.reading
:p laptop.config.my.yabai.spaces.reading
lib.lists.map (r: r.label) laptop.config.my.yabai.rules
:q`),
        'The index changes from `2` to `3`. The layout stays `"stack"` ' +
          'and the gap stays `0`. The list ends with `"mail"`. To keep ' +
          'the change, add `./laptop.nix` to that Mac’s imports.'
      ),
      section(
        'Choose a build for macOS 27',
        'If you need the [Mission Control fixes for macOS 27](' +
          yabaiRepo + yabaiRevision + '/CHANGELOG.md#unreleased) and ' +
          'your package still uses the 7.1.25 release, you can pin a ' +
          'newer source for this Mac. Add `./yabai-macos-27.nix` to ' +
          'your existing imports.',
        {
          title: 'yabai-macos-27.nix',
          code: `{ pkgs, ... }:
{
  # Reuse the Nixpkgs build instructions with a different source
  my.yabai.package = pkgs.yabai.overrideAttrs {
    src = pkgs.fetchFromGitHub {
      owner = "asmvik";
      repo = "yabai";
      rev = "${yabaiRevision}";
      hash = "sha256-1/mI43/LfrhZnpi4IFuZPjKvYQFOJ7fwADxEbFlqcjw=";
    };
  };
}`
        },
        'This snapshot still reports `7.1.25`. [Inspect the build](' +
          '#inspect-the-build) and look for the new executable path. ' +
          'Remove the import to return to the Nixpkgs version.'
      ),
      section(
        'Run the example on macOS',
        'You can stop after [inspecting the build](#inspect-the-build). ' +
          'Starting yabai can rearrange open windows.',
        'In System Settings → Desktop & Dock → Mission Control, enable ' +
          '[Displays have separate Spaces](../catalog/?q=system.settings.applications.systemSettings.desktopAndDock.missionControl.displaysHaveSeparateSpaces). ' +
          'Log out and back in if you changed it. For the workstation ' +
          'example, create two desktops and turn off automatic Space ' +
          'reordering.',
        'If you used `yabai --start-service`, run `yabai --stop-service` ' +
          'first so only ndw’s agent starts yabai. Check the configuration ' +
          'and review the changes before confirming the switch.',
        terminal('darwin check --flake .#mac && darwin switch --ask --flake .#mac'),
        'Allow yabai in System Settings → Privacy & Security → ' +
          'Accessibility. Restart the [agent](../launchd/#inspect-an-agent) ' +
          'as the primary user. These commands assume the default label.',
        terminal(`launchctl kickstart -k "gui/$(id -u)/org.nixos.yabai"
yabai -m config layout
yabai -m config window_gap`),
        'Expect `bsp` and `12` with the original settings. To disable ' +
          'the agent, set `my.yabai.enable = false;` and switch again. ' +
          'Keep the import while you have any `my.yabai` settings.'
      ),
      section(
        'Verify the desktop',
        'With `workstation.nix` enabled, check the desktop indexes, ' +
          'registered rules and signals. Full-screen apps can change ' +
          'the indexes you see in Mission Control.',
        terminal(`yabai -m query --spaces index,label,type,display,is-native-fullscreen
yabai -m rule --list
yabai -m signal --list
yabai -m config --space ndw-reading layout
yabai -m config --space ndw-reading window_gap`),
        'Expect `stack` and `0`. Open a Safari window and switch to ' +
          '`ndw-reading`. If a page gets its title after the window opens, ' +
          'try `yabai -m rule --apply local-preview` once it loads.',
        terminal(`yabai -m query --windows app,title,space,is-floating
cat "$HOME/Library/Caches/yabai-space"
yabai -m config top_padding`),
        'The cache should show the Space index, `ndw-reading` and ' +
          '`stack`. Connect a second display and check the padding ' +
          'again. It should increase from `4` to `16`.'
      ),
      section(
        'Diagnose startup failures',
        'If `yabai -m` can’t connect, check that launchd loaded the ' +
          'agent for `system.primary.user`.',
        terminal('launchctl print "gui/$(id -u)/org.nixos.yabai"'),
        'For a clean exit, check Accessibility and separate Spaces, ' +
          'then [restart the agent](#run-the-example-on-macos). If the ' +
          'job is running, compare its script path with `$rc` from the ' +
          '[latest build](#inspect-the-build).',
        terminal(`tail -n 10 "$HOME/Library/Logs/yabairc.log"
nl -ba "$rc"`),
        'The script stops at the first error even if yabai keeps ' +
          'running. Match the logged line number to the command. ' +
          'For example, a missing second desktop can stop the script ' +
          'before it registers a single rule.'
      ),
      section(
        'Share the module',
        'Move the five shared files into `shared/yabai/`. Keep account ' +
          'settings, package overrides and `laptop.nix` in the host flake. ' +
          'Use `default.nix` to import the directory as one module.',
        { title: 'shared/yabai/default.nix', code: yabaiDesktop.trimEnd() },
        {
          title: 'shared/flake.nix',
          code: `{
  outputs = _: {
    darwin.modules.yabai = ./yabai;
  };
}`
        },
        'Remove `./yabai.nix` and `./workstation.nix` from ' +
          '`configuration.nix`. Load the shared module through a flake ' +
          'input and keep the settings for this Mac in place.',
        {
          title: 'flake.nix',
          code: `{
  inputs.ndw.url = "github:4evy/ndw";
  inputs.shared.url = "path:./shared";

  outputs = inputs: {
    darwin.configurations.mac = inputs.ndw.lib.darwin.system {
      modules = [
        inputs.shared.darwin.modules.yabai
        ./configuration.nix
      ];
    };
  };
}`
        },
        'Track the moved files. Run the [REPL queries](' +
          '#inspect-the-merged-commands) again without changing your ' +
          'imports. The same three files should still contribute four ' +
          'messages each on the workstation.'
      )
    ]
  },
  {
    slug: 'packages',
    source: 'modules/environment/default.nix',
    title: 'Packages',
    summary:
      'Install packages for all users or give one account its own tools ' +
        'and apps.',
    sections: [
      section(
        'Install command-line tools',
        'Add this [module](../modules/) to install `jq` and ripgrep for ' +
          'everyone. ndw supplies `pkgs` from the Nixpkgs revision your ' +
          'configuration selects.',
        samples.Packages
      ),
      section(
        'Check your shell',
        'After `darwin switch --flake .#mac`, open a new shell and check ' +
          'which executables it finds.',
        terminal('command -v jq rg')
      ),
      section(
        'Install fonts',
        'List font packages separately so ndw can install them for all ' +
          'accounts in `/Library/Fonts/ndw`.',
        config(`{ pkgs, ... }:
{
  fonts.packages = [ pkgs.nerd-fonts.jetbrains-mono ];
}`),
        'Switching generations removes old copies that still match the ' +
          'previous build. ndw leaves unrelated files and locally edited ' +
          'copies in place.'
      ),
      section(
        'Install for one user',
        'To install `jq` for the current account, replace `alice` with the ' +
          'short name and `501` with the numeric user ID from these ' +
          'commands.',
        terminal('id -un\nid -u'),
        config(`{ pkgs, ... }:
{
  users.users.alice = {
    uid = 501;
    packages = [ pkgs.jq ];
  };
}`),
        'After switching, open a new managed shell as that user and run ' +
          '`command -v jq`. The account’s profile lives at ' +
          '`/etc/profiles/per-user/alice`. If you see another copy of `jq`, ' +
          'check which profile comes first in `environment.profiles`.'
      ),
      section(
        'Keep account ownership separate',
        'You can install packages for an existing account without letting ' +
          'ndw create or delete it. `system.primary.user` independently ' +
          'selects the account for preferences and launch agents.',
        'Only add accounts and groups to `users.knownUsers` and ' +
          '`users.knownGroups` if ndw should manage their entire lifetime. ' +
          'Removing a definition while keeping its name on the list can ' +
          'delete the record. Keep administrators and system accounts off ' +
          'these lists.'
      ),
      section(
        'Find application bundles',
        'ndw copies bundled apps to `/Applications/Nix Apps` for everyone ' +
          'or `~/Applications/Nix Apps` for one user. Per-user copies ' +
          'require a matching UID and a usable home directory. For a new ' +
          'account, set `home` and enable `createHome`.',
        'When you switch, ndw uses earlier generations’ app lists to ' +
          'remove old copies and preserve unrelated apps.'
      ),
      section(
        'Remove a package',
        'Remove the package from the list and switch again. If it’s still ' +
          'available, check for another module that installs it.'
      )
    ]
  },
  {
    slug: 'files',
    source: 'modules/files/default.nix',
    title: 'Managed files',
    summary:
      'Manage files under /etc and recover the originals when you stop ' +
        'managing them.',
    sections: [
      section(
        'Write a text file',
        'To create `/etc/ndw/editor.conf`, use the path relative to `/etc` ' +
          'as the entry name in a [module](../modules/). Quote the name so ' +
          'Nix treats the dot as part of the filename.',
        config(`{
  environment.files."ndw/editor.conf".text = ''
    tab_width = 2
    use_spaces = true
  '';
}`),
        'ndw links the file through `/etc/static` to the generation you ' +
          'built. To change it, edit the module and switch again. Keep ' +
          'secrets out of `text` and `source` because both put file contents ' +
          'in the Nix store.'
      ),
      section(
        'Use a source file',
        'To manage an existing `editor.conf` beside your module, give the ' +
          'entry a short name and set its destination with `target`. If you ' +
          'supply both `source` and `text`, ndw installs `source`.',
        config(`{
  environment.files.editor = {
    source = ./editor.conf;
    target = "ndw/editor.conf";
  };
}`),
        'Give each destination a unique path, even when you ignore ASCII ' +
          'case. Avoid `static`, backup paths, and parent directories that ' +
          'are unmanaged symlinks.'
      ),
      section(
        'Handle an unmanaged file',
        'If `darwin check` reports “refusing to overwrite unmanaged file”, ' +
          'build the proposed version and compare it with the installed ' +
          'file.',
        terminal(
          'darwin build --flake .#mac\ndiff -u /etc/ndw/editor.conf ./result/etc/ndw/editor.conf'
        ),
        'Merge any local changes you want to keep, or choose another ' +
          'target. To let ndw replace the exact regular file you reviewed, ' +
          'add the first field from this command to `known.hashes`.',
        'For a stock file, `known.macOS = true;` accepts a match against ' +
          'the running system’s template in ' +
          '`/System/Library/Templates/Data/private/etc`.',
        terminal('shasum -a 256 /etc/ndw/editor.conf')
      ),
      section(
        'Restore the original',
        'Before replacing a recognized file, ndw saves it beside the ' +
          'original as `editor.conf.before darwin`. Later replacements keep ' +
          'older backups with numbered suffixes. ndw also recognizes ' +
          '`.before-nix-darwin` and `.orig` backups.',
        'Remove the entry or set `enable = false;` and switch again. If ' +
          'the managed link is intact, ndw restores the latest original or ' +
          'removes the link if there’s no backup. If you replaced the link ' +
          'yourself, ndw leaves your file and its backups in place.'
      )
    ]
  },
  {
    slug: 'homebrew',
    source: 'modules/homebrew',
    title: 'Homebrew',
    summary:
      'Install formulae and casks during a switch and review what cleanup ' +
        'would remove.',
    sections: [
      section(
        'Choose the owner',
        'Start with an existing Homebrew installation. ndw runs Homebrew ' +
          'Bundle as the primary user unless you set `homebrew.user` to ' +
          'another non-root account that owns the installation.'
      ),
      section(
        'Declare a bundle',
        'List command-line tools under `brews` and apps under `casks`. ' +
          'This example installs `tree` and Firefox.',
        samples.Homebrew
      ),
      section(
        'Inspect the Brewfile',
        'Review the generated Brewfile before switching. Activation ' +
          'validates it and installs missing entries. By default, Homebrew ' +
          'skips metadata updates and package upgrades. Installing a package ' +
          'can still upgrade its dependencies.',
        terminal('nix eval --raw .#darwin.configurations.mac.config.homebrew.brewfile')
      ),
      section(
        'Customize the Brewfile',
        'For a formula or cask from a tap, include the tap in the name ' +
          'to trust that entry individually. A short name requires trust ' +
          'on the tap. Review the source before granting trust.',
        'Keep Ruby in `homebrew.extra.config` free of side effects. ' +
          'Homebrew runs it during validation and cleanup checks as well ' +
          'as installation.',
        'Use `homebrew.on.activation.upgrade` to upgrade packages even ' +
          'when `HOMEBREW_BUNDLE_NO_UPGRADE` is set. Skipping upgrades ' +
          'doesn’t pin package versions.'
      ),
      section(
        'Review cleanup',
        'By default, `"none"` keeps unlisted packages. To check for ' +
          'unlisted casks, including ones you installed manually, set the ' +
          'cleanup mode to `"check"` and limit `types` to casks.',
        config(`{
  homebrew.on.activation.cleanup = {
    mode = "check";
    types = [ "cask" ];
  };
}`),
        'Run `darwin check --flake .#mac`. The check stops if it finds ' +
          'unlisted casks so you can review them before removal. If you omit ' +
          '`types`, cleanup covers formulae, casks, and taps.',
        'After installation, `"uninstall"` removes unlisted entries in ' +
          'scope. `"zap"` can also delete associated files and user data. ' +
          'Activation fails if Homebrew still reports entries to remove or ' +
          'ndw can’t verify the result.',
        'Even with a narrow scope, Homebrew cleanup can clear caches, ' +
          'remove old versions and unused dependencies, and replace global ' +
          'trust settings with the Brewfile’s declarations.'
      )
    ]
  },
  {
    slug: 'shells',
    source: 'modules/zsh',
    title: 'Shells',
    summary:
      'Reuse Home Manager’s Bash and Zsh settings in system-wide startup ' +
        'files.',
    sections: [
      section(
        'Home Manager compatibility',
        'ndw follows the `programs.bash` and `programs.zsh` options from ' +
          `[Home Manager ${shellRevision.slice(0, 7)}](${homeManager}${shellRevision})` +
          '. The original port used ' +
          `[revision 6407259](${homeManager}640725978b99076e18e069f6e7d2959124584f8f).`,
        'Copy a Bash or Zsh block into a [Darwin module](../modules/), or ' +
          'import the same file in both configurations. Keep the shared file ' +
          'limited to options both tools understand. Leave `home.file`, ' +
          '`home.packages`, and other Home Manager settings in your home ' +
          'configuration.',
        'Check defaults and merge behavior when you move a block. For ' +
          'example, ndw merges `localVariables` by name and requires valid ' +
          'shell identifiers for `sessionVariables`.',
        'Startup files under `/etc` affect everyone who reads them. ' +
          'Enabling a shell preserves each account’s login shell and ' +
          'personal dotfiles. If both tools configure the same shell, define ' +
          'each plugin or startup command in one place so it runs only once.'
      ),
      section(
        'Register login shells',
        'Use `environment.shells` to add entries to `/etc/shells` alongside ' +
          'the standard macOS shells. ndw installs shell packages in the ' +
          'system profile. For a shell managed by Homebrew, give its ' +
          'absolute path.',
        config(`{ pkgs, ... }:
{
  environment.shells = [ pkgs.zsh "/opt/homebrew/bin/bash" ];
}`),
        'Registering a shell leaves each account’s login shell unchanged.'
      ),
      section(
        'Enable a shell',
        'Save the blocks you need in `shells.nix` and import the file. ' +
          'Both shells get an `ll` alias. In Zsh, `autocd` also lets you ' +
          'change directories by typing a path.',
        {
          title: 'shells.nix',
          code: `{
  programs.zsh = {
    enable = true;
    autocd = true;
    shellAliases.ll = "ls -lah";
    history.ignoreAllDups = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
  };

  programs.bash = {
    enable = true;
    shellAliases.ll = "ls -lah";
    historySize = 20000;
    historyControl = [ "ignoreboth" ];
    historyIgnore = [ "ls" "pwd" ];
  };
}`
        },
        'The [options reference](../options/) lists both Home Manager ' +
          'names and ndw’s dotted names. For example, `shellAliases` and ' +
          '`shell.aliases` refer to the same option, as do Bash’s ' +
          '[historySize](../options/?q=programs.bash.historySize) and ' +
          '`history.size`. Pick one spelling per option because Nix merges ' +
          'values from both.'
      ),
      section(
        'Share aliases',
        'Define an alias once under `environment.shell.aliases` to make it ' +
          'available in both shells.',
        config(`{
  programs.bash.enable = true;
  programs.zsh.enable = true;
  environment.shell.aliases.gs = "git status";
}`)
      ),
      section(
        'Set environment variables',
        'Set a shared value in `environment.variables` and override it for ' +
          'one shell in `sessionVariables`. Here Bash keeps `vi` and Zsh ' +
          'uses `nano`.',
        config(`{
  programs.bash.enable = true;
  programs.zsh.enable = true;
  environment.variables.EDITOR = "vi";
  programs.zsh.sessionVariables.EDITOR = "nano";
}`),
        'Run `echo "$EDITOR"` in a new session of each shell. For apps you ' +
          'open from the Dock, set the [launchd ' +
          'environment](../launchd/#set-the-environment).',
        'ndw skips `null` variables and sets `XDG_STATE_HOME` before ' +
          'expanding profile paths. By default, shells search both ' +
          '`~/.nix-profile` and the XDG state directory’s `nix/profile`.'
      ),
      section(
        'Choose a history file',
        'Zsh normally saves history in `$HOME/.zsh_history`. An absolute ' +
          '`dotDir` or one containing a shell variable moves the default ' +
          'path there. To keep using your existing file, set `history.path` ' +
          'explicitly. ndw leaves old files in place and has no per-user ' +
          '`home.stateVersion` or XDG configuration.',
        config(`{
  programs.zsh = {
    enable = true;
    dotDir = "$HOME/.config/zsh";
    history.path = "$HOME/.zsh_history";
    history.size = 20000;
    history.save = 10000;
  };

  programs.bash = {
    enable = true;
    historyFile = "$HOME/.bash_history";
    historyFileSize = 50000;
  };
}`),
        'Each account’s shell expands these paths at startup. Zsh creates ' +
          'the parent directory only if it’s missing, following ' +
          `[Home Manager’s history change](${homeManager}095fef2f265c3c0da4fe315efba8f8a04495ab34).`
      ),
      section(
        'Order Zsh startup',
        'Put interactive commands in `programs.zsh.initContent`, also ' +
          'available as `init.content`. When adapting older Home Manager ' +
          'examples, rename Zsh’s `initExtra` to `initContent`. Keep ' +
          '`initExtra` for Bash.',
        'Use `lib.modules.mkOrder` to order commands. Order `500` runs ' +
          'early, `550` runs before completion, and `1500` runs after ' +
          'plugins and highlighting. Commands without an explicit order run ' +
          'at `1000`.',
        config(`{ lib, ... }:
{
  programs.zsh = {
    enable = true;
    initContent = lib.modules.mkMerge [
      (lib.modules.mkOrder 550 "zstyle ':completion:*' menu select")
      (lib.modules.mkOrder 1500 "bindkey '^R' history-incremental-search-backward")
    ];
  };
}`),
        'Put commands that can run in noninteractive shells in `envExtra`. ' +
          'In a login shell, `profileExtra` runs before interactive setup ' +
          'and `loginExtra` runs afterward.'
      ),
      section(
        'Load Zsh plugins',
        'Set `src` to the plugin package and `file` to its script relative ' +
          'to `src`. The script defaults to `<name>.plugin.zsh`. Before ' +
          'completion starts, ndw adds the plugin root, packaged ' +
          'completions, and directories in `functions` to `fpath`.',
        config(`{ pkgs, ... }:
{
  programs.zsh = {
    enable = true;
    plugins = [
      {
        name = "wd";
        src = pkgs.zsh-wd;
        file = "share/wd/wd.plugin.zsh";
      }
    ];
  };
}`),
        'If a plugin command is missing, check the script path. ndw skips ' +
          'missing scripts so plugins can provide just completions.',
        'Choose at most one framework (`oh-my-zsh` or `prezto`) and one ' +
          'highlighter (`syntaxHighlighting` or `fastSyntaxHighlighting`).'
      ),
      section(
        'Order Bash startup',
        'In `/etc/bashrc`, login shells run `profileExtra` first. Every ' +
          'shell that reads the file runs `bashrcExtra`. Interactive shells ' +
          'then set up history, shell options, and aliases before running ' +
          '`initExtra`. On Bash 4 or later, completion runs at order `100` ' +
          'within `initExtra`.',
        config(`{
  programs.bash = {
    enable = true;
    enableCompletion = true;
    initExtra = "bind 'set completion-ignore-case on'";
  };
}`),
        'After switching, start a new shell. Run `echo "$BASH_VERSION"` in ' +
          'Bash or `echo "$ZSH_VERSION"` in Zsh to check the running ' +
          'version.'
      )
    ]
  },
  {
    slug: 'settings',
    source: 'modules/system/settings/default.nix',
    title: 'System settings',
    summary:
      'Find a macOS control, read its current value, and save the ' +
        'preferences you want to manage.',
    sections: [
      section(
        'Pick a setting',
        'Search the [settings catalog](../catalog/) for a control as it ' +
          'appears in macOS. For user preferences, set `system.primary.user` ' +
          'to an existing account. This example follows the system ' +
          'appearance schedule and shows the path bar in Finder.',
        config(`{
  system.settings.applications = {
    systemSettings.appearance.appearance = "Auto";
    finder.menuBar.view.showPathBar = true;
  };
}`)
      ),
      section(
        'Inspect current values',
        'To see which Finder preferences differ from known defaults, pass ' +
          'a path relative to `system.settings` to the standalone reader.',
        terminal(
          'nix run github:4evy/ndw#settings-current -- --only applications.finder'
        ),
        'Use `--all` to include defaults or `--scope user` to limit ' +
          'results to user settings. The reader prints only values it can ' +
          'read. Add `--verbose` to see which settings it skipped.'
      ),
      section(
        'Import existing preferences',
        'Choose a new filename because the reader overwrites existing ' +
          'regular files. Review the saved values and remove preferences you ' +
          'want macOS to manage.',
        terminal(`nix run github:4evy/ndw#settings-current -- \\
  --only applications.finder finder.nix`),
        'The file starts at `applications`, one level below ' +
          '`system.settings`. Assign it with `import` as shown here. Adding ' +
          'it to the module’s `imports` list would put `applications` at the ' +
          'top level.',
        config(`{
  system.settings = import ./finder.nix;
}`),
        'To compare the file with your Mac later, use `--against`. The ' +
          'comparison includes readable settings missing from the file. Save ' +
          'with `--all` if you also want a record of the defaults.',
        terminal(`nix run github:4evy/ndw#settings-current -- \\
  --only applications.finder --against finder.nix`)
      ),
      section(
        'Preview a change',
        'Use `--dry-run` to print the commands for one change or a whole ' +
          'file. For a single change, pass the value to `set` as a Nix ' +
          'expression.',
        terminal(`nix run github:4evy/ndw#settings-apply -- \\
  --dry-run set applications.finder.menuBar.view.showPathBar true
nix run github:4evy/ndw#settings-apply -- \\
  --dry-run config finder.nix`),
        'Without `--dry-run`, the command applies changes immediately and ' +
          'may prompt for `sudo` for system settings. It leaves your flake ' +
          'and generation history unchanged.'
      ),
      section(
        'Capture a Dock snapshot',
        'Arrange the Dock the way you want it, then save its apps, ' +
          'folders, and stacks in a new directory beside ' +
          '`configuration.nix`. The capture command works only for settings ' +
          'that accept snapshots.',
        terminal(`nix run github:4evy/ndw#settings-capture -- \\
  applications.systemSettings.desktopAndDock.dock.contents ./dock`),
        'Review the plist files for personal paths before tracking them ' +
          'with your flake. Paste the printed assignment into your module ' +
          'and switch. ndw restores the layout and restarts the Dock. ' +
          'Missing apps appear as question marks until you install them.'
      ),
      section(
        'Save the menu bar and wallpaper',
        'Use `applications.systemSettings.menuBar.layout` with the ' +
          'same capture command to save menu bar items and their order. ' +
          'The snapshot includes Siri and legacy Spotlight state. ' +
          'Spotlight’s icon is unverified without its legacy agent. ' +
          'Control Center’s contents stay outside the snapshot.',
        'A `wallpaper.snapshot` stores paths to personal photos. To ' +
          'bring the images to another Mac, use Nix paths for ' +
          '`wallpaper.photo` or `wallpaper.photos`. These copy the ' +
          'files into the Nix store. A quoted absolute path points to ' +
          'a local file or folder. For an album in Photos, grant ' +
          'Full Disk Access to the terminal you use to rebuild.',
        'Use names from System Settings for built-in wallpapers. ' +
          'macOS downloads individual aerials as needed and skips ' +
          'preloading a whole shuffle. Number desktops in Mission ' +
          'Control order to override the shared wallpaper.',
        'Save an image as `work.jpg` beside the module for desktop 1. ' +
          'Desktop 2 uses an aerial and the remaining desktops use the ' +
          'shared picture.',
        config(`{
  system.settings.applications.systemSettings.wallpaper = {
    picture = "Radial Sky Blue";
    spaces."1".photo = ./work.jpg;
    spaces."2".aerial = "Tahoe Day";
  };
}`)
      ),
      section(
        'Assign keyboard shortcuts',
        'Use a boolean to toggle a saved shortcut without losing its ' +
          'keys. To replace it, combine modifiers (`⌃⌥⇧⌘`) with a US ' +
          'keyboard character, a named key such as `Return`, an arrow, ' +
          'or `F1` through `F20`. Mission Control also accepts a single ' +
          'modifier, `fn F11`, or `"-"` to disable a shortcut.',
        'For app menus, use the exact title or a submenu path such as ' +
          '`Format->Font->Bold`. Each listed app gets only the shortcuts ' +
          'you supply. Other apps keep theirs. For services, copy the ID ' +
          'from `settings-current` after changing the shortcut in macOS.'
      ),
      section(
        'Resolve overlapping preferences',
        'If two options write the same preference, keep one definition and ' +
          'run the checks again. For example, ' +
          '`system.defaults.finder.ShowPathbar` overlaps with ' +
          '`finder.menuBar.view.showPathBar` in the first example.',
        'For keys outside the catalog, group preferences by domain in ' +
          '`system.defaults.CustomUserPreferences`. Use ' +
          '`CustomUserPreferencesByHost` for values specific to this Mac or ' +
          '`CustomSystemPreferences` for system-wide values. Each key can ' +
          'hold a scalar, an array, or a dictionary.',
        config(`{
  system.defaults.CustomUserPreferences."com.example.Editor" = {
    TabWidth = 2;
    ShowLineNumbers = true;
  };
}`)
      ),
      section(
        'Release a preference',
        'Set a preference to `null` to leave the stored value alone. To ' +
          'delete it, use `"unset"` where the option type allows it. ' +
          'Removing a key from custom defaults also leaves its last value in ' +
          'place. Some changes take effect only after you reopen the app or ' +
          'log out and back in.'
      )
    ]
  },
  {
    slug: 'networking',
    source: 'modules/networking/default.nix',
    title: 'Networking',
    summary:
      'Choose a host name and set DNS servers and search domains for each ' +
        'network service you manage.',
    sections: [
      section(
        'Name the Mac',
        'Use `computerName` for the display name in Sharing and `hostName` ' +
          'for the command line and remote login. Bonjour uses ' +
          '`localHostName` with `.local` appended. By default it takes its ' +
          'name from `hostName`.',
        config(`{
  networking = {
    computerName = "Studio Mac";
    hostName = "studio";
  };
}`),
        'When you omit the configuration name, the [darwin ' +
          'command](../cli/#select-a-host) uses `LocalHostName`. After this ' +
          'switch it looks for `studio`, so pass `--flake .#mac` to keep ' +
          'selecting `mac`.'
      ),
      section(
        'Identify a network service',
        'List network services and check their current DNS settings. Copy ' +
          'the exact name, such as `Wi-Fi`, omitting the `*` that marks a ' +
          'disabled service.',
        terminal(
          'networksetup -listallnetworkservices\n' +
          'networksetup -getdnsservers "Wi-Fi"\n' +
          'networksetup -getsearchdomains "Wi-Fi"'
        )
      ),
      section(
        'Set DNS and search domains',
        'ndw writes both lists to every service in `knownNetworkServices`. ' +
          'Each list defaults to empty, which clears its existing manual ' +
          'values. Before switching, substitute the server and domain for ' +
          'your network.',
        config(`{
  networking = {
    knownNetworkServices = [ "Wi-Fi" ];
    dns = [ "192.168.1.1" ];
    search = [ "home.arpa" ];
  };
}`),
        'Run the two `-get` commands again after switching. ndw skips ' +
          'services it can’t find. If you drop a service from the list, it ' +
          'keeps its last settings.'
      ),
      section(
        'Manage firewall rules',
        'Turn on `networking.applicationFirewall.enable` separately ' +
          'from the app lists. Use absolute paths or packages with ' +
          '`meta.mainProgram`. Each executable must exist at activation ' +
          'and paths can’t contain unexpanded shell variables.',
        '`blockAllIncoming` takes priority over `allowedApplications`. ' +
          'Removing an entry leaves its rule in place. Move it between ' +
          '`allowedApplications` and `blockedApplications` to change ' +
          'the rule, or use `socketfilterfw --remove` to delete it.'
      )
    ]
  },
  {
    slug: 'launchd',
    source: 'modules/launchd',
    title: 'launchd',
    summary:
      'Run a job for the primary user at login or for the whole system at ' +
        'boot.',
    sections: [
      section(
        'Choose a domain',
        'Choose `launchd.agents` for jobs that run as ' +
          '`system.primary.user` and `launchd.daemons` for system jobs. ' +
          'Agents use the graphical session by default.'
      ),
      section(
        'Add an agent',
        'Give the agent a name and a script. Put native launchd keys under ' +
          '`config`. Here `RunAtLoad` tells launchd to write the time to the ' +
          'user’s cache when the job loads.',
        config(`{
  launchd.agents.login-time = {
    enable = true;
    script = "/bin/date > \\"$HOME/Library/Caches/last-login.txt\\"";
    config.RunAtLoad = true;
  };
}`)
      ),
      section(
        'Set the environment',
        'Agents start outside your interactive shell, so supply their ' +
          'tools and variables directly. This job adds `jq` to its own ' +
          '`PATH` and reads `PROJECT` from its environment.',
        config(`{ pkgs, ... }:
{
  launchd.agents.example = {
    enable = true;
    path = [ pkgs.jq ];
    environment.variables.PROJECT = "notes";
    script = ''
      jq -n '{project: env.PROJECT}' > "$HOME/Library/Caches/project.json"
    '';
    config.RunAtLoad = true;
  };
}`),
        'To share variables across the primary user’s launchd session, set ' +
          '`launchd.environment.variables`. ndw restarts the Dock when those ' +
          'values change. Reopen other apps to pick up the changes.'
      ),
      section(
        'Pass arguments to a job',
        'Use `script` for multiline shell code. Extra ' +
          '`config.ProgramArguments` become positional arguments in the ' +
          'script. With a legacy single-line `command`, append arguments ' +
          'using `serviceConfig.ProgramArguments = ' +
          'lib.modules.mkAfter [ "arg" ];`.',
        'Use `config` for keys in `launchd.plist(5)` and `extra.config` ' +
          'for keys ndw hasn’t declared. A valid plist can still contain ' +
          'keys that launchd ignores in the selected domain.'
      ),
      section(
        'Inspect an agent',
        'By default, ndw prefixes the job name with `org.nixos`. In the ' +
          'primary user’s graphical session, look up the agent by that label ' +
          'and read its output. A job that runs once can show as stopped ' +
          'after it succeeds.',
        terminal(
          'launchctl print "gui/$(id -u)/org.nixos.login-time"\n' +
          'cat "$HOME/Library/Caches/last-login.txt"'
        )
      ),
      section(
        'Control loading',
        'Set `load.on.activation = false;` to install a job now and load ' +
          'it at the next boot or login. If the graphical session is ' +
          'unavailable, agents can load at the next login.',
        'To keep an installed job disabled across restarts, set ' +
          '`config.Disabled = true;`. This takes precedence over ' +
          '`load.on.activation`. Clear the override with `false` or `null`.'
      ),
      section(
        'Start a job before the Nix store mounts',
        'Set both `launcher.enable` and `wait.for.store` to `false`. ' +
          'Use a native `config.Program` or `config.ProgramArguments` ' +
          'that works without the store. Omit `script` and `path`.'
      ),
      section(
        'Replace an existing job',
        'List the original plists in `known.sources`. ndw compares ' +
          'their values before taking over a job and can restore a ' +
          'matching source if loading the replacement fails.',
        'To restore a plist when you remove a job, set ' +
          '`on.remove.restore` to a plist with the same label. Unless ' +
          'it’s disabled, ndw starts it when its domain is available.',
        'A change to a store path in `restart.triggers` restarts the ' +
          'job on activation. Edits to mutable files don’t trigger a ' +
          'restart. If unloading exceeds `launchd.stop.timeout`, ' +
          'activation stops and keeps its recovery journal.'
      )
    ]
  },
  {
    slug: 'activation',
    source: 'modules/system/activation.nix',
    title: 'Activation',
    summary:
      'Check a generation before switching and recover if activation ' +
        'fails.',
    sections: [
      section(
        'Run checks',
        'Run the checks as part of a build on the target Mac. They run as ' +
          'root and inspect local accounts and files. Confirm that ' +
          '`system.primary.user` exists and resolve any [file ' +
          'conflicts](../files/#handle-an-unmanaged-file).',
        terminal('darwin check --flake .#mac')
      ),
      section(
        'Switch generations',
        'A switch repeats the checks, probes permissions, and applies ' +
          'steps in dependency order. Once the steps finish, ndw updates ' +
          '`/run/current-system` and the system profile.',
        terminal('darwin switch --flake .#mac')
      ),
      section(
        'Write an activation step',
        'To run commands during a switch, add a named step to your ' +
          '[module](../writing-modules/). This step checks the generated ' +
          'JSON before activation and prints the project name after the ' +
          '[files step](../files/) installs it.',
        config(`{ lib, pkgs, ... }:
{
  environment.files."ndw/project.json".text =
    lib.strings.toJSON { project = "notes"; };

  system.activation.steps.reportProject = {
    deps = [ "files" ];
    runtimeInputs = [ pkgs.jq ];

    checks = ''
      jq -e '.project | type == "string"' \\
        "$system/etc/ndw/project.json" >/dev/null
    '';

    text = ''
      jq -r '.project' /etc/ndw/project.json
    '';
  };
}`),
        'Every `checks` block runs before any step’s `text`, regardless of ' +
          '`deps`. Read candidate files under `$system` because `/etc` may ' +
          'still point to the previous generation.',
        'Keep `checks` read-only. Use `prepare` for permission probes that ' +
          'preserve the current configuration. Write `text` so you can ' +
          'safely retry it. All steps share a root shell, so put commands ' +
          'that exit early in a subshell.',
        'List prerequisites by name in `deps`. Missing steps and ' +
          'dependency cycles fail the build. To replay a step during boot ' +
          'recovery, set `on.boot = true;` on the step and all its ' +
          'dependencies.'
      ),
      section(
        'Recover a failed switch',
        'Find the stage and step in the error message. A failed check ' +
          'stops the switch before it applies changes. If a later step ' +
          'fails, earlier changes can remain in place.',
        'Fix the cause and retry, or reactivate a generation that worked. ' +
          'ndw records pending attempts so the next activation can reconcile ' +
          'files and launchd jobs. You may need to undo changes from custom ' +
          'commands yourself.'
      ),
      section(
        'Roll back',
        'Find the current generation in the list. By default, `darwin ' +
          'rollback` selects the preceding generation. If a failed switch ' +
          'left the desired generation current, pass its number to reapply ' +
          'it.',
        terminal('darwin generations'),
        'Replace `12` with a number from the list and review the changes ' +
          'before confirming. Rollback reactivates that build. It can’t ' +
          'restore deleted data or undo edits to your flake.',
        terminal('darwin rollback --generation 12 --ask')
      ),
      section(
        'Restore boot steps',
        'To restore runtime links or managed files, replay the boot steps ' +
          'from the last successful generation. Repair skips `prepare` and ' +
          'preserves the profile and pending attempts. If automatic recovery ' +
          'fails, check `/var/log/darwin-activation.log`.',
        terminal('darwin repair')
      )
    ]
  },
  {
    slug: 'cli',
    source: 'rebuild',
    title: 'CLI commands',
    summary:
      'Build a configuration, preview a switch, or return to an earlier ' +
        'system generation with darwin.',
    sections: [
      section(
        'Select a host',
        'Use `--flake .#mac` to select `darwin.configurations.mac` from ' +
          'the current directory. This takes precedence over a legacy ' +
          '`darwinConfigurations.mac` entry. Specify the name when [several ' +
          'Macs share a flake](../modules/#share-configuration).',
        'If you omit the name, `darwin` uses `--hostname` or the Mac’s ' +
          '`LocalHostName`. If you omit the flake, it looks for ' +
          '`/etc/nix-darwin/flake.nix` first and then checks the current ' +
          'directory.',
        terminal('scutil --get LocalHostName\ndarwin build --flake . --hostname mac')
      ),
      section(
        'Build',
        'Print the new system’s store path without activating it. Nix also ' +
          'creates a `./result` link unless you pass `--no-link`.',
        terminal('darwin build --flake .#mac')
      ),
      section(
        'Inspect a configuration',
        'Use `option` to list the children of a group or inspect a single ' +
          'option’s value, default and source files in the selected flake.',
        terminal(
          'darwin option programs.zsh --flake .#mac\n' +
            'darwin option programs.zsh.enable --flake .#mac'
        ),
        'Use `version` to see the revisions recorded by the active system. ' +
          'Both commands accept `--json`.',
        terminal('darwin version --json'),
        'Load the configuration in the Nix REPL to inspect values and ' +
          'trace them back to their declarations.',
        terminal('darwin repl --flake .#mac'),
        'Enter `config.system.primary.user` to see the account name or ' +
          '`options.system.primary.user.declarations` to find the declaring ' +
          'files. Exit with `:q`.'
      ),
      section(
        'Check and switch',
        'Use `--dry-run` to see what Nix would build. Use `--dry` to build ' +
          'the candidate, print its path, and compare its packages and sizes ' +
          'with `/run/current-system` when available. Review module edits ' +
          'separately for changes to settings and hooks.',
        terminal(
          'darwin switch --dry-run --flake .#mac\ndarwin switch --dry --flake .#mac'
        ),
        'Neither preview runs activation checks. Run `check` to inspect ' +
          'this Mac, then `switch --ask` to review the changes before ' +
          '[activation](../activation/). The previews and `check` leave the ' +
          'flake lock file untouched.',
        terminal(
          'darwin check --flake .#mac && darwin switch --ask --flake .#mac'
        )
      ),
      section(
        'Reuse a local build',
        'To switch to the exact build you checked, pass the same local ' +
          'store path to both commands. Use a trusted build because its ' +
          'activation script runs as root. With `--store-path`, omit ' +
          '`--flake`, `--hostname`, and Nix build flags.',
        terminal(`system=$(darwin build --flake .#mac) &&
  darwin check --store-path "$system" &&
  darwin switch --ask --store-path "$system"`)
      ),
      section(
        'Use nh',
        'Set `programs.nh.enable = true;` to install nh with ndw’s flake ' +
          'selection and activation. Set `programs.nh.darwinFlake` for `nh ' +
          'darwin`. An explicit command-line flake takes priority over ' +
          '`NH_DARWIN_FLAKE`, which takes priority over `NH_FLAKE`.',
        terminal('nh darwin switch .#mac --dry\nnh darwin switch .#mac --ask')
      ),
      section(
        'Schedule generation cleanup',
        'Set `programs.nh.clean.enable = true;` to prune system ' +
          'generations and run Nix garbage collection. User profiles ' +
          'and other garbage collection roots stay in place.',
        'The schedule uses launchd calendar fields. Cleanup keeps the ' +
          'selected generation, the newest `keep.count` generations, ' +
          'and all generations within `keep.since`, even after a rollback.'
      ),
      section(
        'Generations',
        'Choose a generation number from the list and replace `12` to ' +
          'preview a [rollback](../activation/#roll-back). If you switched ' +
          'with `--profile-name` or `--profile`, pass the same flag to both ' +
          'commands to see that profile’s history.',
        terminal('darwin generations\ndarwin rollback --dry --generation 12')
      ),
      section(
        'Repair',
        'Replay [boot recovery steps](../activation/#restore-boot-steps) ' +
          'from the last successful system without building another ' +
          'generation.',
        terminal('darwin repair')
      )
    ]
  },
  {
    slug: 'options',
    source: 'modules',
    title: 'Options',
    summary:
      'Search by option name or purpose, then expand an entry to see its ' +
        'type, default, and Nix example.',
    sections: []
  },
  {
    slug: 'catalog',
    source: 'modules/system/settings/catalog',
    title: 'Settings catalog',
    summary:
      'Find a setting by its macOS label or Nix name. Use null to leave ' +
        'the stored value alone or "unset" to delete it where supported.',
    sections: []
  },
  {
    slug: 'library',
    source: 'lib/default.nix',
    title: 'Library',
    summary:
      'Evaluate modules, pass extra arguments, and reuse a package set ' +
        'across configurations.',
    sections: [
      section(
        'Evaluate a system',
        'Pass a module list to `inputs.ndw.lib.darwin.system`. The result ' +
          'includes the merged configuration, option declarations, packages, ' +
          'library, and system derivation. This expression reads the primary ' +
          'account name.',
        {
          title: 'Nix',
          code: `let
  mac = inputs.ndw.lib.darwin.system {
    modules = [ ./configuration.nix ];
  };
in mac.config.system.primary.user`
        }
      ),
      section(
        'Extend the module list',
        'To try a change while keeping the original modules, call ' +
          '`extendModules` on the result.',
        {
          title: 'Nix',
          code: `mac.extendModules {
  modules = [ { programs.zsh.enable = true; } ];
}`
        }
      ),
      section(
        'Pass extra arguments',
        'Pass values that `imports` needs through `special.args`. This ' +
          'example passes the [shortcuts module](../writing-modules/) ' +
          'from the flake’s `outputs` to `configuration.nix`.',
        {
          title: 'flake.nix',
          code: `darwin.configurations.mac = inputs.ndw.lib.darwin.system {
  special.args.shortcutsModule = ./shortcuts.nix;
  modules = [ ./configuration.nix ];
};`
        },
        config(`{ shortcutsModule, ... }:
{
  imports = [ shortcutsModule ];
  my.shortcuts.enable = true;
}`),
        'Use `special.args` with `lib.darwin.system` and `specialArgs` ' +
          'with `extendModules` or `lib.darwinSystem`. Leave reserved names ' +
          'such as `lib`, `config`, `options`, and `pkgs` to the module ' +
          'system.'
      ),
      section(
        'Choose a package set',
        'By default, ndw imports its pinned Nixpkgs with `nixpkgs.config` ' +
          'and `nixpkgs.overlays`. It merges configuration keys recursively, ' +
          'concatenates `allowUnfreePackages` lists, and combines package ' +
          'override results.',
        'To reuse an existing `aarch64-darwin` package set, configure it ' +
          'first and pass it as `pkgs` to `lib.darwin.system`. Leave ' +
          '`nixpkgs.config` and `nixpkgs.overlays` empty in your modules.'
      ),
      section(
        'Declare options with ndw helpers',
        'In a module, `lib` includes both Nixpkgs helpers and ' +
          '`lib.darwin`. Use `mkDefaultOption` to declare a fallback, or ' +
          '`mkNullableOption` to accept `null` and use it as the default.',
        {
          title: 'Nix',
          code: `{ lib, ... }:
let
  inherit (lib.darwin.options) mkDefaultOption mkNullableOption;
in
{
  options.my.editor = {
    tabWidth = mkDefaultOption lib.types.ints.positive 2
      "Spaces per indentation level.";
    font = mkNullableOption lib.types.str "Preferred font.";
  };
}`
        },
        'A declaration’s default applies when no module supplies a value. ' +
          '`lib.modules.mkDefault` lowers the priority so other modules ' +
          'can [override it](../modules/#combine-definitions).'
      ),
      section(
        'Document an option',
        'Give `description` one short statement about the effect or ' +
          'value. Put a concrete value in `example`. If the computed ' +
          'default would be hard to read, show its Nix expression with ' +
          '`defaultText`.',
        'Nixpkgs reserves `meta.longDescription` for packages. For ' +
          'module options, put setup instructions in a guide and keep ' +
          'essential warnings in a separate paragraph of `description`.'
      ),
      section(
        'Use flake-parts',
        'Add `inputs.ndw.flakeModules.default` to the `imports` passed to ' +
          '`mkFlake`. Export modules under `flake.darwin.modules` and ' +
          'systems under `flake.darwin.configurations`. The adapter assigns ' +
          'modules the `darwin` class and accepts the legacy names ' +
          '`flake.darwinModules` and `flake.darwinConfigurations`.'
      )
    ]
  }
];

export const titleBySlug = Object.fromEntries(
  articles.map(({ slug, title }) => [slug, title])
);

export function sourceURL(article: Article) {
  const kind = article.source.includes('.') ? 'blob' : 'tree';
  return [repo, kind, 'HEAD', article.source].join('/');
}

export function path(slug: string) {
  return slug ? `${base}/${slug}/` : `${base}/`;
}

// Guide prose supports inline code and links between pages
export function* inline(text: string) {
  let start = 0;
  for (const match of text.matchAll(/`([^`]+)`|\[([^\]]+)\]\(([^)]+)\)/g)) {
    const [token, code, label, href] = match;
    yield text.slice(start, match.index);
    yield href ? { label, href } : { code };
    start = match.index + token.length;
  }
  yield text.slice(start);
}

export function asMarkdown(article: Article) {
  return [
    '# ' + article.title,
    article.summary,
    ...article.sections.flatMap(({ title, body }) => [
      '## ' + title,
      ...body.map((block) =>
        typeof block === 'string'
          ? block
          : [
              ...(/\.nix$|^Nix REPL$/.test(block.title)
                ? [`**${block.title}**\n`]
                : []),
              '```' + (block.title === 'Terminal' ? 'sh' : 'nix'),
              block.code,
              '```'
            ].join('\n')
      )
    ])
  ].join('\n\n');
}
