<script lang="ts">
  import { ArrowRight, ListTree } from '@lucide/svelte';
  import { Button } from '#lib/components/ui/button/index.ts';
  import Copy from './Copy.svelte';
  import { path, samples } from './docs';
  import { pageIcon } from './icons';

  let {
    summary,
    snippets
  }: { summary: string; snippets: Record<string, string> } = $props();

  const guides = [
    { slug: 'migration', title: 'Migrate from nix-darwin' },
    { slug: 'modules', title: 'Organize your modules' },
    { slug: 'catalog', title: 'Find a macOS setting' }
  ];
  const examples = Object.entries(samples);
  let selected = $state(0);
  const [label, example] = $derived(examples[selected]);
</script>

<header
  class="intro relative isolate col-span-full grid gap-x-7 gap-y-6 py-8 wide:gap-x-(--gap) wide:py-12 @2xl:grid-cols-[1fr_minmax(20rem,0.97fr)] @min-[65rem]:px-[5%]"
>
  <hgroup class="self-end">
    <h1
      id="page-title"
      class="text-[clamp(1.875rem,12cqw,2.375rem)] leading-[1.05] font-semibold tracking-[-0.055em] compact:text-[clamp(2.5rem,5.25cqw,4rem)]"
    >
      Configure macOS<br />with <span class="text-brand">Nix</span>
    </h1>
    <p
      class="mt-4 max-w-[46ch] leading-relaxed tracking-tight text-pretty text-body wide:text-lg"
    >
      {summary}
    </p>
  </hgroup>
  <nav
    aria-label="Quick links"
    class="flex flex-wrap gap-2 self-start @min-[19rem]:gap-3"
  >
    <Button
      href={path('quick-start')}
      class="h-10 border-orange-800/40 bg-[#c4440d] px-2.5 text-white @min-[19rem]:px-4 shadow-xs hover:bg-orange-800"
      size="lg"
    >
      Quick start <ArrowRight />
    </Button>
    <Button
      href={path('options')}
      class="h-10 px-2.5 shadow-xs @min-[19rem]:px-4"
      variant="outline"
      size="lg"
    >
      <ListTree class="@max-[19rem]:hidden" /> Browse options
    </Button>
  </nav>

  <figure
    class="sample numbered wrapped m-0 min-w-0 self-center bg-background text-foreground shadow-lg shadow-orange-950/10 dark:bg-soft dark:shadow-black/25 @2xl:col-start-2 @2xl:row-span-2 @2xl:row-start-1"
  >
    <figcaption class="gap-1 bg-soft py-0 pl-3 font-sans compact:pl-5">
      <fieldset class="mr-auto flex gap-3 compact:gap-5">
        <legend class="sr-only">Configuration example</legend>
        {#each examples as [name], i}
          <label
            class={[
              'relative flex h-11 cursor-pointer items-center border-b-2 border-transparent pt-0.5 font-medium text-muted-foreground hover:text-foreground wide:text-sm',
              'has-checked:border-brand has-checked:text-foreground forced-colors:has-checked:underline',
              'has-focus-visible:outline-2 has-focus-visible:-outline-offset-2 has-focus-visible:outline-action'
            ]}
          >
            <input
              type="radio"
              class="sr-only"
              name="example"
              value={i}
              bind:group={selected}
            />
            {name}
          </label>
        {/each}
      </fieldset>
      {#key selected}
        <Copy label={'Copy ' + label + ' example'} value={example.code} />
      {/key}
    </figcaption>
    {@html snippets[example.code]}
  </figure>
</header>

<nav
  aria-label="Explore the docs"
  class="col-span-full grid divide-y border-y @2xl:grid-cols-3 @2xl:divide-x @2xl:divide-y-0"
>
  {#each guides as guide}
    {@const Icon = pageIcon(guide.slug)}
    <a
      href={path(guide.slug)}
      class={[
        'group flex items-center gap-3 py-4 text-sm font-medium tracking-tight transition-colors hover:bg-soft hover:text-action',
        '@2xl:justify-center @2xl:gap-2 @min-[54rem]:gap-3 @min-[54rem]:py-5 @min-[54rem]:text-base'
      ]}
    >
      <Icon class="size-5 text-action" strokeWidth={1.8} />
      <span>{guide.title}</span>
      <ArrowRight
        size={16}
        class="@max-2xl:ml-auto text-muted-foreground transition-transform group-hover:translate-x-0.5 group-hover:text-action"
      />
    </a>
  {/each}
</nav>
