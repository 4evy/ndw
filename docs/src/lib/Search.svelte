<script lang="ts">
  import { goto } from '$app/navigation';
  import { tick } from 'svelte';
  import {
    ArrowUp,
    ArrowDown,
    Search,
    SearchX,
    CornerDownLeft
  } from '@lucide/svelte';
  import * as Dialog from '#lib/components/ui/dialog/index.ts';
  import { Kbd } from '#lib/components/ui/kbd/index.ts';
  import { articles, path, anchor, titleBySlug } from './docs';
  import { pageIcon } from './icons';
  import {
    loadOptions,
    matches,
    optionURL,
    type IndexedOption
  } from './options';

  let { open = $bindable(false) } = $props();
  let query = $state('');
  let active = $state(0);
  let options = $state.raw<IndexedOption[]>([]);
  let failed = $state(false);
  let list: HTMLUListElement;
  let loading: Promise<void>;

  $effect(() => {
    if (!open) return;
    query = '';
    active = 0;
    failed = false;
    loading = loadOptions()
      .then((data) => {
        options = data;
      })
      .catch(() => {
        failed = true;
      });
  });

  const guides = articles.map((article) => ({
    title: article.title,
    href: path(article.slug),
    slug: article.slug,
    label: '',
    sections: article.sections.map(({ title, body }) => ({
      title,
      text: [title, ...body.map((b) => (typeof b === 'string' ? b : b.code))]
        .join(' ')
        .toLowerCase()
    })),
    text: [article.title, article.summary].join(' ').toLowerCase()
  }));
  const suggestions = [
    'quick-start',
    'writing-modules',
    'migration',
    'cli',
    'options',
    'catalog'
  ].map((slug) => ({
    slug,
    href: path(slug),
    title: titleBySlug[slug],
    label: '',
    section: 'Quick links'
  }));

  const results = $derived.by(() => {
    const term = query.trim().toLowerCase();
    if (!term) return suggestions;

    const words = term.split(/\s+/);
    const includes = (text: string) =>
      words.every((word) => text.includes(word));
    const { pages = [], others = [] } = Object.groupBy(guides, (guide) =>
      includes(guide.title.toLowerCase()) ? 'pages' : 'others'
    );
    const topics = others.flatMap((guide) => {
      const match =
        guide.sections.find((s) => includes(s.title.toLowerCase())) ??
        guide.sections.find((s) => includes(s.text));
      if (!match) return includes(guide.text) ? [guide] : [];
      return [
        {
          ...guide,
          title: match.title,
          label: guide.title,
          href: guide.href + '#' + anchor(match.title)
        }
      ];
    });
    const settings = matches(options, term)
      .slice(0, 30)
      .map((option) => {
        const { parts } = option;
        return {
          title: parts.at(-1) || option.name,
          label: parts.slice(0, -1).join(' › '),
          href: optionURL(option),
          slug: option.setting ? 'catalog' : 'options',
          section: 'Options and settings'
        };
      });
    function rank(title: string) {
      const lower = title.toLowerCase();
      if (lower === term) return 0;
      return includes(lower) ? 1 : 2;
    }

    const guidesFound = [...pages, ...topics]
      .sort((a, b) => rank(a.title) - rank(b.title))
      .map((result) => ({
        ...result,
        section: 'Documentation'
      }));
    if (
      settings[0] &&
      (settings[0].title.toLowerCase() === term || term.includes('.'))
    )
      return [...settings, ...guidesFound];
    return [...guidesFound, ...settings];
  });

  async function navigate(event: KeyboardEvent) {
    if (event.isComposing) return;
    if (event.key === 'Enter') {
      event.preventDefault();
      // Resolve exact option names before accepting the first guide match
      if (query.trim() && !options.length && !failed) {
        const input = query;
        await loading;
        if (!open || query !== input) return;
      }
      if (!results[active]) return;
      const href = results[active].href;
      open = false;
      await goto(href);
    } else if (results.length && ['ArrowDown', 'ArrowUp'].includes(event.key)) {
      event.preventDefault();
      active =
        (active + (event.key === 'ArrowDown' ? 1 : -1) + results.length) %
        results.length;
      await tick();
      document
        .getElementById('result-' + active)
        ?.scrollIntoView({ block: 'nearest' });
    }
  }
</script>

<Dialog.Root bind:open>
  <Dialog.Content
    class="top-3.5 max-h-[calc(100dvh-2rem)] translate-y-0 grid-cols-1 gap-0 overflow-auto p-0 shadow-2xl sm:top-[min(16dvh,150px)] sm:max-w-xl [@media(max-height:480px)]:top-3.5"
    showCloseButton={false}
  >
    <Dialog.Title class="sr-only">Search documentation</Dialog.Title>
    <search
      aria-label="Documentation"
      class="flex items-center gap-2 border-b px-3 compact:gap-3 compact:px-4"
    >
      <Search size={19} class="text-muted-foreground" />
      <input
        type="search"
        id="docs-query"
        aria-label="Search docs and options"
        placeholder="Search docs…"
        class="my-1.5 h-11 min-w-0 flex-1 rounded px-1 text-base placeholder:text-muted-foreground"
        bind:value={query}
        oninput={() => {
          active = 0;
          list.scrollTop = 0;
        }}
        onkeydown={navigate}
        role="combobox"
        aria-autocomplete="list"
        aria-controls="results"
        aria-expanded={results.length > 0}
        aria-activedescendant={results[active] ? 'result-' + active : undefined}
      />
      <Dialog.Close class="min-h-8" aria-label="Close search (Esc)">
        <Kbd class="border">Esc</Kbd>
      </Dialog.Close>
    </search>
    <ul
      class="max-h-[52dvh] min-w-0 overflow-y-auto p-2"
      bind:this={list}
      role="listbox"
      id="results"
      hidden={!results.length}
      aria-label="Results"
    >
      {#each results as result, i}
        {@const Icon = pageIcon(result.slug)}
        <li role="presentation">
          {#if results[i - 1]?.section !== result.section}
            <p
              class="px-3 pt-2 pb-1.5 text-xs font-medium text-muted-foreground"
              aria-hidden="true"
            >
              {result.section}
            </p>
          {/if}
          <a
            href={result.href}
            id={'result-' + i}
            role="option"
            aria-selected={active === i}
            tabindex="-1"
            onpointermove={() => (active = i)}
            onclick={() => (open = false)}
            class="flex min-h-11 items-center gap-3 rounded-lg px-3 py-2.5 font-medium wrap-anywhere aria-selected:bg-tint aria-selected:text-action forced-colors:aria-selected:outline [&_svg]:shrink-0"
          >
            <Icon
              size={17}
              strokeWidth={1.75}
              class={active !== i ? 'text-muted-foreground' : ''}
            />
            <span class="flex-1">
              <span class="sr-only">{result.section}, </span>
              {result.title}
              {#if result.label}
                <small
                  class="mt-0.5 block text-xs font-normal text-muted-foreground"
                >
                  {result.label}
                </small>
              {/if}
            </span>
            {#if active === i}<CornerDownLeft size={15} />{/if}
          </a>
        </li>
      {/each}
    </ul>
    <output for="docs-query" class="text-muted-foreground">
      {#if !results.length}
        <span class="grid justify-items-center gap-2 p-6 text-center">
          {#if options.length || failed}
            <SearchX size={24} />
            <strong class="font-semibold text-foreground">No matches</strong>
            Search for a guide, an option, or a macOS setting.
          {:else}
            Searching…
          {/if}
        </span>
      {:else if query && !options.length && !failed}
        <span class="block px-5 pb-3 text-xs">Searching options…</span>
      {:else if query}
        <span class="sr-only">
          {results.length}
          {results.length === 1 ? 'result' : 'results'} shown
        </span>
      {/if}
      {#if failed}
        <span class="block border-t p-3">
          Reopen search to try loading options again.
        </span>
      {/if}
    </output>
    <footer
      class="hidden items-center gap-1 border-t bg-soft px-4 py-2.5 text-xs text-muted-foreground sm:flex"
    >
      <Kbd class="border bg-background">
        <ArrowUp /><span class="sr-only">Up</span>
      </Kbd>
      <Kbd class="border bg-background">
        <ArrowDown /><span class="sr-only">Down</span>
      </Kbd>
      <span class="mr-3 ml-1">Navigate</span>
      <Kbd class="border bg-background">
        <CornerDownLeft /><span class="sr-only">Enter</span>
      </Kbd>
      <span class="ml-1">Open</span>
    </footer>
  </Dialog.Content>
</Dialog.Root>
