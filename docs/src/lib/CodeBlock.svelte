<script lang="ts">
  import { MediaQuery } from 'svelte/reactivity';
  import { ChevronDown, SquareTerminal, WrapText } from '@lucide/svelte';
  import nix from 'simple-icons/icons/nixos.svg?url';
  import { Button } from '#lib/components/ui/button/index.ts';
  import type { Code } from './docs';
  import Copy from './Copy.svelte';

  let {
    block,
    snippet,
    excerpt
  }: { block: Code; snippet: string; excerpt?: string } = $props();
  const terminal = $derived(block.title === 'Terminal');
  const multiline = $derived(block.code.includes('\n'));
  const numbered = $derived(!terminal && block.title !== 'Nix REPL' && multiline);
  let expanded = $state(false);
  const narrow = new MediaQuery('(width < 42rem)');
  let wrapped = $derived(narrow.current || !!excerpt);
</script>

<figure
  class:wrapped
  class:command={terminal && !multiline}
  class:numbered={numbered && (!excerpt || expanded)}
>
  <figcaption>
    {#if terminal}
      <SquareTerminal size={16} class="shrink-0" />
    {:else}
      <span class="nix" style:mask-image={'url("' + nix + '")'}></span>
    {/if}
    <span class="mr-auto">{block.title}</span>
    {#if excerpt}
      <Button
        variant="ghost"
        size="sm"
        class="gap-1 px-1 font-sans text-xs text-action compact:px-2"
        aria-expanded={expanded}
        onclick={() => (expanded = !expanded)}
      >
        {#if narrow.current}
          {expanded ? 'Excerpt' : 'Full file'}
        {:else}
          {expanded ? 'Show excerpt' : 'Show full file'}
        {/if}
        <ChevronDown class={expanded ? 'rotate-180' : ''} />
      </Button>
    {/if}
    <Button
      variant="ghost"
      size="icon-sm"
      aria-label="Wrap lines"
      title="Wrap lines"
      aria-pressed={wrapped}
      class="aria-pressed:text-action"
      onclick={() => (wrapped = !wrapped)}
    >
      <WrapText />
    </Button>
    <Copy
      label={excerpt ? 'Copy full file' : 'Copy code'}
      showLabel={excerpt && !narrow.current ? 'plain' : false}
      class={excerpt ? 'font-sans' : ''}
      value={block.code}
    />
  </figcaption>
  {@html excerpt && !expanded ? excerpt : snippet}
</figure>
