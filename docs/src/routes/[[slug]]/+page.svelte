<script lang="ts">
  import '../../app.css';
  import { onMount, tick, type Snippet } from 'svelte';
  import { afterNavigate } from '$app/navigation';
  import { page } from '$app/state';
  import {
    ArrowLeft,
    ArrowRight,
    ArrowUpRight,
    Command,
    Menu,
    ChevronRight,
    Search,
    List,
    Link,
    CircleDot,
    FileCode2,
    ChevronDown,
    ArrowUp
  } from '@lucide/svelte';
  import logo from '../../../../.github/logo.svg?no-inline';
  import github from 'simple-icons/icons/github.svg?url';
  import { Kbd } from '#lib/components/ui/kbd/index.ts';
  import { Button } from '#lib/components/ui/button/index.ts';
  import * as Dialog from '#lib/components/ui/dialog/index.ts';
  import Introduction from '#lib/Introduction.svelte';
  import Navigation from '#lib/Navigation.svelte';
  import Reference from '#lib/Reference.svelte';
  import CodeBlock from '#lib/CodeBlock.svelte';
  import Copy from '#lib/Copy.svelte';
  import Theme from '#lib/Theme.svelte';
  import SearchDialog from '#lib/Search.svelte';
  import {
    articles,
    titleBySlug,
    groups,
    repo,
    sourceURL,
    path,
    anchor,
    inline,
    asMarkdown
  } from '#lib/docs.ts';
  import { pageIcon } from '#lib/icons.ts';
  import type { PageProps } from './$types';

  let { data }: PageProps = $props();
  const article = $derived(articles[data.index]);
  const group = $derived(
    groups.find((group) => group.slugs.includes(article.slug))
  );
  const related = $derived(
    article.slug === 'catalog'
      ? ['settings', 'options']
      : ['modules', 'catalog']
  );
  const shortcuts = [
    ['quick-start', 'Quick start'],
    ['options', 'Options'],
    ['catalog', 'Settings catalog'],
    ['cli', 'CLI']
  ];
  let mac = $state(true);
  onMount(() => {
    mac = /Mac|iPhone|iPad/.test(navigator.platform);
  });
  let menu = $state(false);
  let search = $state(false);
  let outline = $state(false);
  let activeSection = $state('');
  let scrolled = $state(false);

  function shortcut(event: KeyboardEvent) {
    if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') {
      event.preventDefault();
      menu = false;
      search = !search;
    }
  }

  const headings = $derived(article.sections.map((s) => anchor(s.title)));

  function trackSection() {
    scrolled = window.scrollY > window.innerHeight;
    const bottom =
      window.scrollY > 0 &&
      window.scrollY + window.innerHeight >=
        document.documentElement.scrollHeight - 2;
    const target = page.url.hash.slice(1);
    const top = (id: string) =>
      document.getElementById(id)?.getBoundingClientRect().top ?? Infinity;
    const fits = document.documentElement.scrollHeight <= window.innerHeight;
    if ((bottom || fits) && headings.includes(target) && top(target) >= 60) {
      activeSection = target;
    } else {
      activeSection =
        (bottom ? headings.at(-1) : headings.findLast((id) => top(id) < 150)) ??
        headings[0] ??
        '';
    }
  }

  afterNavigate(async () => {
    outline = false;
    await tick();
    trackSection();
  });
</script>

<svelte:head>
  <title>{article.title} · ndw docs</title>
  <meta name="description" content={article.summary} />
  <link rel="icon" href={logo} />
</svelte:head>
<svelte:window
  onkeydown={shortcut}
  onscroll={trackSection}
  onresize={trackSection}
  onhashchange={trackSection}
/>

{#snippet brand()}
  <a
    class="flex w-fit shrink-0 items-center gap-1.5 text-2xl leading-none font-bold tracking-tighter compact:gap-2 compact:text-[1.625rem]"
    href={path('')}
    aria-label="ndw Docs home"
    onclick={() => (menu = false)}
  >
    <span
      class="nix size-7 compact:size-8"
      style:mask-image={'url("' + logo + '")'}
    ></span>ndw
    <span
      class="ml-1 border-l border-muted-foreground/35 pl-3 text-sm font-medium tracking-tight text-muted-foreground max-[26.25rem]:hidden compact:text-base"
    >
      Docs
    </span>
  </a>
{/snippet}

{#snippet contents()}
  {#each article.sections as section}
    {@const id = anchor(section.title)}
    <a
      class="section-link"
      href={'#' + id}
      aria-current={activeSection === id ? 'location' : undefined}
      onclick={() => (outline = false)}
    >
      {section.title}
    </a>
  {/each}
{/snippet}

{#snippet resources(mobile = false)}
  <nav
    aria-label="Page resources"
    class={[
      'mt-5 gap-x-5 gap-y-1 border-t pt-4',
      mobile ? 'flex flex-wrap wide:hidden' : 'grid'
    ]}
  >
    {#if article.sections.length && (!mobile || !article.slug)}
      <Copy
        value={asMarkdown(article)}
        label="Copy page"
        showLabel={mobile ? true : 'plain'}
      />
    {/if}
    <a class="rail-link wide:w-full wide:px-2" href={sourceURL(article)}>
      <FileCode2 size={16} /> View source <ArrowUpRight
        class="wide:ml-auto"
        size={14}
      />
    </a>
    <a class="rail-link wide:w-full wide:px-2" href={repo + '/issues/new'}>
      <CircleDot size={16} /> Report an issue <ArrowUpRight
        class="wide:ml-auto"
        size={14}
      />
    </a>
  </nav>
{/snippet}

<a
  href={article.slug ? '#article' : '#content'}
  class="sr-only focus:not-sr-only focus:fixed focus:top-3 focus:left-3 focus:z-40 focus:bg-background focus:p-2"
>
  Skip to content
</a>
<header
  class="sticky top-0 z-30 flex h-(--header) items-center border-b bg-background/95 px-3 backdrop-blur-md max-[22.25rem]:px-1 compact:px-[calc(var(--gutter)+max(0px,(100%-var(--shell))/2))]"
>
  <Button
    variant="ghost"
    size="icon"
    class="mr-1 sidebar:hidden"
    aria-label="Open navigation"
    aria-haspopup="dialog"
    aria-expanded={menu}
    onclick={() => (menu = true)}
  >
    <Menu class="size-5" />
  </Button>
  {@render brand()}
  <nav
    aria-label="Shortcuts"
    class="ml-7 hidden h-full items-stretch gap-4 text-sm font-medium text-body wide:flex min-[74rem]:ml-(--gap) min-[74rem]:gap-6"
  >
    {#each shortcuts as [slug, label]}
      <a
        class="flex items-center border-b-2 border-transparent pt-0.5 hover:text-action aria-[current=page]:border-brand aria-[current=page]:text-action"
        href={path(slug)}
        aria-current={article.slug === slug ? 'page' : undefined}
      >
        {label}
      </a>
    {/each}
  </nav>
  <button
    class="ml-auto flex size-9 items-center justify-center gap-2.5 rounded-lg text-sm compact:mx-auto compact:w-[clamp(17rem,33vw,27rem)] wide:mr-6 wide:ml-auto wide:w-[clamp(16rem,23vw,25rem)] compact:border compact:bg-soft compact:px-3 compact:text-muted-foreground compact:hover:border-muted-foreground"
    aria-haspopup="dialog"
    aria-expanded={search}
    aria-keyshortcuts="Meta+k Control+k"
    onclick={() => (search = true)}
  >
    <Search size={17} />
    <span class="max-compact:sr-only">Search documentation…</span>
    <Kbd
      aria-hidden="true"
      class="max-compact:hidden ml-auto border bg-background px-1.5 text-xs"
    >
      {#if mac}<Command />{:else}Ctrl{/if} K
    </Kbd>
  </button>
  <a
    href={repo}
    aria-label="View ndw on GitHub"
    class="flex size-9 shrink-0 items-center justify-center gap-2 text-sm font-medium hover:text-action compact:mr-4 sidebar:mr-5 sidebar:w-auto"
  >
    <img src={github} class="size-4.5 dark:invert" alt="" />
    <span class="max-sidebar:hidden">GitHub</span><ArrowUpRight
      size={14}
      class="text-muted-foreground max-sidebar:hidden"
    />
  </a>
  <Theme />
</header>

<Dialog.Root bind:open={menu}>
  <Dialog.Content
    class="fixed top-0 left-0 block h-dvh w-80 translate-x-0 translate-y-0 overflow-auto rounded-none px-4 pt-4 pb-8"
  >
    <Dialog.Title class="sr-only">Browse documentation</Dialog.Title>
    {@render brand()}
    <Navigation current={article.slug} close={() => (menu = false)} />
  </Dialog.Content>
</Dialog.Root>
<SearchDialog bind:open={search} />

<main id="content" tabindex="-1" class="@container page-grid">
  {#if !article.slug}
    <Introduction summary={article.summary} snippets={data.snippets} />
  {/if}
  {#snippet layout(results?: Snippet, index?: Snippet)}
    <article
      id="article"
      aria-labelledby="page-title"
      tabindex="-1"
      class="@container min-w-0 pb-9 compact:pb-17"
    >
      {#if article.slug}
        <header
          class={[
            'grid grid-cols-[1fr_auto] items-center pt-(--page-top)',
            article.sections.length && 'wide:border-b wide:pb-7'
          ]}
        >
          <p class="flex items-center gap-2 text-sm font-medium text-action">
            <a
              href={path('')}
              class="text-muted-foreground hover:text-action max-[23rem]:hidden"
            >
              Docs
            </a>
            <ChevronRight
              class="size-3.5 text-muted-foreground max-[23rem]:hidden"
            />
            {group?.title}
          </p>
          {#if article.sections.length}
            <Copy
              value={asMarkdown(article)}
              label="Copy page"
              showLabel
              class="wide:hidden"
            />
          {/if}
          <h1
            id="page-title"
            class="col-span-full mt-3 mb-3 text-[2.1875rem] leading-[1.1] font-semibold tracking-tighter compact:text-[clamp(2.375rem,3.4vw,3rem)]"
          >
            {article.title}
          </h1>
          <p
            class="col-span-full text-[1.0625rem] leading-relaxed tracking-tight text-pretty text-muted-foreground compact:text-lg compact:text-balance"
          >
            {article.summary}
          </p>
        </header>
      {/if}
      {#if article.sections.length}
        <details
          class="group border-b wide:hidden"
          class:mt-5={!!article.slug}
          class:border-t={!!article.slug}
          bind:open={outline}
        >
          <summary class="flex items-center gap-2 py-3.5 text-sm font-medium">
            <List size={16} /> On this page <ChevronDown
              class="ml-auto group-open:rotate-180"
              size={16}
            />
          </summary>
          <nav class="mb-3.5 ml-0.5" aria-label="On this page">
            {@render contents()}
          </nav>
        </details>
        {#each article.sections as section}
          {@const id = anchor(section.title)}
          <section
            class="mt-8 first-of-type:mt-(--page-top) compact:mt-10 @min-[44rem]:text-[1.0625rem]"
          >
            <h2
              {id}
              tabindex="-1"
              class="text-[1.375rem] leading-snug font-semibold tracking-tight compact:text-2xl"
            >
              <a href={'#' + id} class="group inline-flex items-center gap-2">
                {section.title}
                <Link
                  size={16}
                  class="shrink-0 opacity-0 group-hover:opacity-60 group-focus:opacity-60"
                />
              </a>
            </h2>
            {#each section.body as block}
              {#if typeof block === 'string'}
                <p class="description">
                  {#each inline(block) as part}
                    {#if typeof part === 'string'}{part}{:else if part.href}<a
                        class="text-action underline underline-offset-3"
                        href={part.href}
                      >
                        {part.label}
                      </a>{:else}<code>{part.code}</code>{/if}
                  {/each}
                </p>
              {:else}
                <CodeBlock
                  {block}
                  snippet={data.snippets[block.code]}
                  excerpt={block.excerpt && data.snippets[block.excerpt]}
                />
              {/if}
            {/each}
          </section>
        {/each}
      {:else if results}
        {@render results()}
      {/if}

      <nav class="mt-11 grid grid-cols-2 gap-3" aria-label="Adjacent pages">
        {#each [-1, 1] as offset}
          {@const item = articles[data.index + offset]}
          {#if item}
            <a
              href={path(item.slug)}
              rel={offset > 0 ? 'next' : 'prev'}
              class={[
                'flex items-center gap-2 rounded-lg border p-3 text-sm font-semibold wrap-anywhere transition-colors hover:border-brand hover:text-action [&_svg]:shrink-0',
                'compact:gap-3.5 compact:px-4 compact:py-3.5 compact:text-[0.9375rem]',
                offset > 0 && 'col-start-2 justify-end text-right'
              ]}
            >
              {#if offset < 0}<ArrowLeft size={17} />{/if}
              <span>
                <small class="block text-xs font-normal text-muted-foreground">
                  {offset < 0 ? 'Previous' : 'Next'}
                </small>{item.title}
              </span>
              {#if offset > 0}<ArrowRight size={17} />{/if}
            </a>
          {/if}
        {/each}
      </nav>
      {@render resources(true)}
    </article>

    <aside class="rail hidden px-1 wide:block" aria-label="Page tools">
      {#if article.sections.length}
        <nav aria-label="On this page" class="pl-2">
          <h2 class="rail-heading"><List class="size-4" /> On this page</h2>
          {@render contents()}
        </nav>
      {:else if index}
        {@render index()}
        <nav class="mt-6 border-t pt-5" aria-label="Related pages">
          <h2 class="rail-heading px-2">Related pages</h2>
          {#each related as slug}
            {@const Icon = pageIcon(slug)}
            <a class="rail-link w-full px-2" href={path(slug)}>
              <Icon size={16} />{titleBySlug[slug]}
            </a>
          {/each}
        </nav>
      {/if}
      {@render resources()}
      {#if scrolled}
        <a class="rail-link mt-4 px-2" href="#content">
          <ArrowUp size={16} />Back to top
        </a>
      {/if}
    </aside>
  {/snippet}

  <Navigation current={article.slug} />
  {#key article.slug}
    {#if article.sections.length}
      {@render layout()}
    {:else}
      <Reference catalog={article.slug === 'catalog'} {layout} />
    {/if}
  {/key}
</main>
