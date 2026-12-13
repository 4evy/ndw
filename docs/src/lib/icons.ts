import {
  BookOpen,
  Rocket,
  ArrowRightLeft,
  Boxes,
  FileCode2,
  Columns2,
  Package,
  Files,
  Network,
  Beer,
  SquareTerminal,
  SlidersHorizontal,
  Workflow,
  Zap,
  Terminal,
  ListTree,
  PanelsTopLeft,
  Library
} from '@lucide/svelte';

const icons = new Map([
  ['', BookOpen],
  ['quick-start', Rocket],
  ['migration', ArrowRightLeft],
  ['modules', Boxes],
  ['writing-modules', FileCode2],
  ['yabai', Columns2],
  ['packages', Package],
  ['files', Files],
  ['homebrew', Beer],
  ['shells', SquareTerminal],
  ['settings', SlidersHorizontal],
  ['networking', Network],
  ['launchd', Workflow],
  ['activation', Zap],
  ['cli', Terminal],
  ['options', ListTree],
  ['catalog', PanelsTopLeft],
  ['library', Library]
]);

export const pageIcon = (slug: string) => icons.get(slug) ?? BookOpen;
