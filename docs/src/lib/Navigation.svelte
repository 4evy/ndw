<script lang="ts">
  import { ChevronDown } from '@lucide/svelte';
  import { groups, articles, path, titleBySlug } from './docs';
  import { pageIcon } from './icons';

  let { current, close }: { current: string; close?: () => void } = $props();
  let nav: HTMLElement;

  $effect(() => {
    const link = nav.querySelector<HTMLAnchorElement>(
      `a[href="${path(current)}"]`
    );
    const pane = close ? nav.parentElement : nav;
    if (!pane || !link) return;
    const group = link.closest('details');
    if (group) group.open = true;

    // Reveal the current page without scrolling the article
    const top =
      link.getBoundingClientRect().top - pane.getBoundingClientRect().top;
    if (top < 0 || top + link.offsetHeight > pane.clientHeight)
      pane.scrollTop += top - pane.clientHeight / 2;
  });
</script>

<nav
  bind:this={nav}
  style:--pages={articles.length}
  class={close ? 'mt-7' : 'rail hidden sidebar:block'}
  aria-label="Documentation"
>
  {#each groups as group}
    <details open class="group mt-5 first:mt-0 [@media(max-height:780px)]:mt-3">
      <summary class="rail-heading justify-between px-3 hover:text-action">
        {group.title}
        <ChevronDown
          size={15}
          class="-rotate-90 text-muted-foreground group-open:rotate-0"
        />
      </summary>
      <ul role="list" aria-label={group.title}>
        {#each group.slugs as slug}
          {@const Icon = pageIcon(slug)}
          <li>
            <a
              href={path(slug)}
              aria-current={current === slug ? 'page' : undefined}
              onclick={close}
              class="nav-item"
            >
              <Icon class="size-[1.05rem]" strokeWidth={1.75} />
              {titleBySlug[slug]}
            </a>
          </li>
        {/each}
      </ul>
    </details>
  {/each}
</nav>
