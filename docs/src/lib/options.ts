import { resolve } from '$app/paths';
import { path } from './docs';

export type Option = {
  name: string;
  readOnly: boolean;
  type: string;
  default: string | null;
  example: string | null;
  description: string | null;
};

// Parse paths and normalize searchable fields once per downloaded reference
function indexOption(option: Option) {
  const setting = option.name.startsWith('system.settings.');
  const menu = setting && option.description?.split('\n', 1)[0].split(' > ');
  const parts = menu && menu.length > 1 ? menu : [];
  return {
    ...option,
    nameParts: option.name.split('.'),
    setting,
    parts,
    searchName: normalize(option.name),
    searchLabel: normalize(parts.at(-1) ?? ''),
    searchText: normalize(option.description ?? '')
  };
}

export type IndexedOption = ReturnType<typeof indexOption>;

let request: Promise<IndexedOption[]> | undefined;

export function loadOptions() {
  request ??= fetch(resolve('options.json'))
    .then((response) => {
      if (!response.ok) throw new Error('Could not load options');
      return response.json();
    })
    .then((options: Option[]) => options.map(indexOption))
    .catch((error) => {
      request = undefined;
      throw error;
    });
  return request;
}

function normalize(text: string) {
  return text.toLowerCase().replace(/[‑‐]/g, '-');
}

export function matches(options: IndexedOption[], search: string) {
  const term = normalize(search.trim());
  if (!term) return options;
  const terms = term.split(/\s+/);
  const {
    exact = [],
    primary = [],
    secondary = []
  } = Object.groupBy(
    options,
    ({ searchName: name, searchLabel, searchText }) => {
      if (name === term || searchLabel === term) return 'exact';
      if (terms.every((word) => name.includes(word))) return 'primary';
      return terms.every(
        (word) => name.includes(word) || searchText.includes(word)
      )
        ? 'secondary'
        : 'unmatched';
    }
  );
  return exact.concat(primary, secondary);
}

export function optionURL(option: IndexedOption) {
  const query = new URLSearchParams({ q: option.name });
  return `${path(option.setting ? 'catalog' : 'options')}?${query}`;
}

export function categoryOf(option: IndexedOption, catalog: boolean) {
  if (!catalog) return option.nameParts[0];
  const { parts } = option;
  if (parts[0] === 'System Settings') return parts[1];
  if (parts.length) return parts[0];
  if (option.name.endsWith('.desktopAndDock.dock.contents'))
    return 'Desktop & Dock';
  if (option.name.endsWith('.menuBar.layout')) return 'Menu Bar';
  if (option.name.includes('.systemSettings.wallpaper.')) return 'Wallpaper';
  return 'Other';
}
