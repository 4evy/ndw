import type { Option } from './options';

export function valueType(option: Option) {
  return option.type
    .replace(/^null or /, '')
    .replace(/ or value "unset" \(singular enum\)$/, '');
}

// Only offer literals that are valid as the entire option value
export function exampleChoices(option: Option) {
  const type = valueType(option);
  if (type.startsWith('boolean or a shortcut'))
    return ['true', 'false', '"⌘⇧S"'];
  if (type === 'boolean' || type.startsWith('boolean or '))
    return ['true', 'false'];
  if (/^one of (?:"[^"]*"|-?\d+)(?:, (?:"[^"]*"|-?\d+))*$/.test(type))
    return type.match(/"[^"]*"|-?\d+/g) ?? [];
  return [];
}

export function bounds(option: Option) {
  const match = valueType(option).match(
    /^integer( or floating point number)? between ([\d.-]+) and ([\d.-]+) \(both inclusive\)$/
  );
  if (!match) return;
  return { min: Number(match[2]), max: Number(match[3]), integer: !match[1] };
}

const itemNames: Record<string, string> = {
  'homebrew.brews': 'ripgrep',
  'homebrew.casks': 'firefox',
  'homebrew.cargo.packages': 'bat',
  'homebrew.cargoPackages': 'bat',
  'homebrew.uv.tools': 'ruff',
  'homebrew.taps': 'example/tools'
};

// These fields apply only to a particular wallpaper or photo source
const wallpaperSources: Record<string, string> = {
  'aerial.shuffle': 'name = "Shuffle Landscape";',
  'color.gradient': 'name = "Plum";',
  'color.shuffle': 'name = "Random";',
  'color.randomly': 'name = "Random";',
  'dynamicWallpaper.appearance': 'name = "Tahoe";',
  'dynamicWallpaper.color': 'name = "Macintosh";',
  'photo.placement': 'path = ./wallpaper.jpg;',
  'photos.placement': 'album = "Vacation";',
  'photos.shuffle': 'album = "Vacation";',
  'photos.randomly': 'album = "Vacation";'
};

// Expand documentation placeholders into concrete Nix attribute and list paths
export function exampleCode(option: Option, value: string) {
  if (option.readOnly) return `config.${option.name}`;
  const name = option.name
    .replace('spaces.<name>', 'spaces."1"')
    .replace('users.users.<name>', 'users.users.alice')
    .replace('groups.<name>', 'groups.design')
    .replace('history.<name>', 'history.files')
    .replace('<name>', 'example');
  if (name.includes('.wallpaper.')) {
    const source = wallpaperSources[name.split('.').slice(-2).join('.')];
    if (source) {
      const last = name.lastIndexOf('.');
      return `${name.slice(0, last)} = {\n  ${source}\n  ${name.slice(last + 1)} = ${value};\n};`;
    }
  }
  const [list, key] = name.split('.*.');
  if (!key) return `${name} = ${value};`;

  const fields: Record<string, string> = {};
  if (itemNames[list]) {
    const prefix =
      key === 'trusted' && list !== 'homebrew.taps' ? 'example/tools/' : '';
    fields.name = JSON.stringify(prefix + itemNames[list]);
  }
  if (list === 'programs.zsh.plugins') {
    fields.name = '"hello"';
    fields.src = './plugins/hello';
    fields.file = '"hello.plugin.zsh"';
  }
  if (key.startsWith('folder.'))
    fields['folder.path'] = '"/Users/alice/Downloads"';
  fields[key] = value;
  const body = Object.entries(fields)
    .map(([field, v]) => `    ${field} = ${v.replaceAll('\n', '\n    ')};`)
    .join('\n');
  return `${list} = [\n  {\n${body}\n  }\n];`;
}
