<script lang="ts">
  import { onMount, tick, type Snippet } from 'svelte';
  import { page } from '$app/state';
  import { afterNavigate, replaceState } from '$app/navigation';
  import { Search, ChevronDown, X, SearchX, ListFilter } from '@lucide/svelte';
  import { Button } from '#lib/components/ui/button/index.ts';
  import { Kbd } from '#lib/components/ui/kbd/index.ts';
  import {
    loadOptions,
    matches,
    type IndexedOption,
    categoryOf
  } from './options';
  import ReferenceEntry from './ReferenceEntry.svelte';

  let {
    catalog,
    layout
  }: {
    catalog: boolean;
    layout: Snippet<[Snippet, Snippet]>;
  } = $props();

  const batch = 25;
  const numbers = new Intl.NumberFormat('en-US');
  let options = $state.raw<IndexedOption[]>([]);
  let failed = $state(false);
  let count = $state(batch);
  let query = $state('');
  let category = $state('');
  let field: HTMLInputElement;
  let start: HTMLElement;
  let entries = $state<HTMLUListElement>();

  afterNavigate(() => {
    query = page.url.searchParams.get('q') ?? '';
    category = page.url.searchParams.get('category') ?? '';
    count = batch;
  });

  function load() {
    failed = false;
    loadOptions()
      .then((data) => (options = data))
      .catch(() => (failed = true));
  }
  onMount(load);

  const allLabel = $derived(catalog ? 'All categories' : 'All modules');
  const list = $derived(
    catalog ? options.filter((option) => option.setting) : options
  );
  const results = $derived(matches(list, query));
  const groups = $derived(Map.groupBy(results, (o) => categoryOf(o, catalog)));
  const filtered = $derived(category ? (groups.get(category) ?? []) : results);
  const categories = $derived.by(() => {
    const names = [...groups.keys()];
    if (category && !groups.has(category)) names.push(category);
    return names.sort();
  });

  function filter(value: string, group = category) {
    query = value;
    category = group;
    const url = new URL(page.url.href);
    url.hash = '';
    url.searchParams.delete('examples');
    for (const [key, term] of [
      ['q', query],
      ['category', category]
    ]) {
      if (term) url.searchParams.set(key, term);
      else url.searchParams.delete(key);
    }
    replaceState(url, page.state);
    count = batch;
    if (start.getBoundingClientRect().top < 0)
      start.scrollIntoView({ block: 'start' });
  }

  function focusSearch(event: KeyboardEvent) {
    if (
      event.key !== '/' ||
      event.metaKey ||
      !event.ctrlKey ||
      event.isComposing ||
      event.altKey ||
      document.querySelector('[role="dialog"]')
    )
      return;
    event.preventDefault();
    field.focus();
  }

  async function showMore() {
    const next = count;
    count += batch;
    await tick();
    entries?.children[next]?.querySelector('summary')?.focus();
  }
</script>

<svelte:window onkeydown={focusSearch} />

{#snippet index()}
  <fieldset>
    <legend class="rail-heading px-2">
      <ListFilter size={16} />
      {catalog ? 'Categories' : 'Modules'}
    </legend>
    {#each ['', ...categories] as group (group)}
      <label
        class={[
          'group relative flex cursor-pointer items-center justify-between gap-1.5 rounded-lg px-2 py-1.5 text-sm text-body hover:bg-soft has-checked:bg-tint has-checked:font-semibold',
          'has-checked:text-action forced-colors:has-checked:outline',
          'has-focus-visible:outline-2 has-focus-visible:-outline-offset-2 has-focus-visible:outline-action'
        ]}
      >
        <input
          class="sr-only"
          type="radio"
          id={category === group ? 'active-category' : undefined}
          name="category"
          value={group}
          checked={category === group}
          onchange={() => filter(query, group)}
        />
        {group || allLabel}
        <span
          class="min-w-7 rounded-md bg-soft px-1.5 text-center text-xs leading-5 text-muted-foreground tabular-nums group-has-checked:bg-background/80 group-has-checked:text-action"
        >
          {numbers.format(
            group ? (groups.get(group)?.length ?? 0) : results.length
          )}
        </span>
      </label>
    {/each}
  </fieldset>
  <a
    class="sr-only focus:not-sr-only focus:block focus:p-2 focus:text-sm focus:text-action"
    href={filtered.length ? '#reference-results' : '#filter-query'}
  >
    {filtered.length ? 'Go to results' : 'Back to search'}
  </a>
{/snippet}

{#snippet content()}
  <section bind:this={start} aria-label={catalog ? 'Settings' : 'Options'}>
    <search
      aria-label={catalog ? 'Settings' : 'Options'}
      class="sticky top-(--header) z-10 grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-2 border-b bg-background pt-4 text-sm wide:grid-cols-1 [@media(max-height:560px)]:static"
    >
      <Search
        size={17}
        class="pointer-events-none z-10 col-start-1 row-start-1 ml-3 text-muted-foreground max-[24rem]:hidden"
      />
      <input
        id="filter-query"
        bind:this={field}
        type="search"
        value={query}
        aria-label={catalog ? 'Search settings' : 'Search options'}
        aria-keyshortcuts="Control+/"
        placeholder={catalog ? 'Search settings…' : 'Search options…'}
        oninput={(event) => filter(event.currentTarget.value)}
        class={[
          'col-start-1 row-start-1 h-11 w-full min-w-0 rounded-lg border border-input bg-soft pl-9 text-base shadow-xs transition-colors placeholder:text-muted-foreground hover:border-action focus:bg-background',
          'max-[24rem]:pl-2.5 max-[24rem]:placeholder:text-sm compact:text-sm [&::-webkit-search-cancel-button]:hidden',
          query ? 'pr-9' : 'pr-2 compact:pr-16'
        ]}
      />
      {#if query}
        <button
          class="col-start-1 row-start-1 mr-1 grid size-8 justify-self-end place-items-center rounded text-muted-foreground hover:bg-soft"
          aria-label="Clear search"
          onclick={() => {
            filter('');
            field.focus();
          }}
        >
          <X size={16} />
        </button>
      {:else}
        <Kbd
          class="col-start-1 row-start-1 mr-3 justify-self-end border bg-background max-compact:hidden pointer-coarse:hidden"
        >
          Ctrl /
        </Kbd>
      {/if}
      <select
        id="filter-category"
        class="col-start-2 row-start-1 h-11 max-w-[34vw] truncate rounded-lg border border-input bg-soft transition-colors hover:border-action focus:bg-background px-2 shadow-xs compact:max-w-48 wide:hidden"
        aria-label={catalog ? 'Category' : 'Module'}
        value={category}
        onchange={(e) => filter(query, e.currentTarget.value)}
      >
        <option value="">{catalog ? 'Category' : 'Module'}</option>
        {#each categories as group}
          <option value={group}>
            {group} ({numbers.format(groups.get(group)?.length ?? 0)})
          </option>
        {/each}
      </select>
      <a
        class="sr-only max-wide:hidden focus:not-sr-only focus:mt-2 focus:w-fit focus:p-1 focus:text-action"
        href="#active-category"
      >
        Filter by {catalog ? 'category' : 'module'}
      </a>
      <p
        class="col-span-full flex min-h-12 items-center justify-between gap-2 text-muted-foreground"
      >
        <output
          for="filter-query filter-category"
          class="wrap-anywhere [&_strong]:font-semibold [&_strong]:text-foreground"
        >
          {#if failed}
            Couldn’t load {catalog ? 'settings' : 'options'}.
          {:else if !options.length}
            Loading {catalog ? 'settings' : 'options'}…
          {:else}
            <strong>{numbers.format(filtered.length)}</strong>
            {catalog ? 'setting' : 'option'}{filtered.length === 1 ? '' : 's'}
            {#if category}
              in <strong>{category}</strong>{/if}
          {/if}
        </output>
        {#if failed}
          <Button size="sm" variant="outline" onclick={load}>Retry</Button>
        {:else if query || category}
          <Button
            size="sm"
            variant="ghost"
            onclick={() => {
              filter('', '');
              field.focus();
            }}
          >
            Clear filters
          </Button>
        {/if}
      </p>
    </search>
    {#if filtered.length}
      <ul id="reference-results" role="list" tabindex="-1" bind:this={entries}>
        {#each filtered.slice(0, count) as option (option.name)}
          <ReferenceEntry
            {option}
            {catalog}
            expanded={filtered.length === 1 ||
              query.trim().toLowerCase() === option.name.toLowerCase()}
          />
        {/each}
      </ul>
      {#if filtered.length > count}
        <Button class="mt-5 w-full" variant="outline" onclick={showMore}>
          Show {Math.min(batch, filtered.length - count)} more <ChevronDown />
        </Button>
      {/if}
    {:else if options.length}
      <p
        class="grid justify-items-center gap-1.5 py-10 text-center text-sm text-muted-foreground"
      >
        <SearchX size={24} />
        <strong class="text-base text-foreground">No matches</strong>
        Try fewer words or clear the filters.
      </p>
    {/if}
  </section>
{/snippet}

{@render layout(content, index)}
