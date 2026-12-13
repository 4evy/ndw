<script lang="ts">
  import { Check, Copy, ClipboardX } from '@lucide/svelte';
  import { Button } from '#lib/components/ui/button/index.ts';
  import { onDestroy } from 'svelte';

  let {
    value,
    label,
    showLabel = false,
    class: className
  }: {
    value: string;
    label: string;
    showLabel?: boolean | 'plain';
    class?: string;
  } = $props();

  let status = $state('');
  let timer: ReturnType<typeof setTimeout>;
  async function copy() {
    try {
      await navigator.clipboard.writeText(value);
      status = 'Copied';
    } catch {
      status = 'Copy failed';
    }
    clearTimeout(timer);
    timer = setTimeout(() => (status = ''), 1800);
  }
  onDestroy(() => clearTimeout(timer));
</script>

<Button
  size={showLabel ? 'sm' : 'icon'}
  variant={showLabel === true ? 'outline' : 'ghost'}
  class={[
    className,
    showLabel === true
      ? 'h-8 px-3 text-[13px] shadow-xs'
      : showLabel === 'plain'
        ? 'h-9 justify-start gap-2.5 px-2 text-sm font-normal text-muted-foreground hover:bg-soft hover:text-action'
        : 'hover:bg-current/10 hover:text-inherit'
  ]}
  aria-label={label}
  title={status || label}
  onclick={copy}
>
  {#if status === 'Copied'}<Check />{:else if status}<ClipboardX />{:else}<Copy
    />{/if}
  {#if showLabel}<span>{status || label}</span>{/if}
</Button>
<output class="sr-only">{status}</output>
