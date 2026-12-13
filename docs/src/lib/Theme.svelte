<script lang="ts">
  import { Sun, Moon, Monitor } from '@lucide/svelte';
  import { onMount } from 'svelte';

  const choices = [
    { mode: 'light', icon: Sun },
    { mode: 'system', icon: Monitor },
    { mode: 'dark', icon: Moon }
  ] as const;
  let selected = $state('system');

  onMount(() => {
    selected = document.documentElement.dataset.theme || 'system';
  });

  function select(mode: string) {
    selected = mode;
    document.documentElement.dataset.theme = mode;
    try {
      localStorage.theme = mode;
    } catch {}
  }
</script>

<fieldset
  class="ml-1 flex shrink-0 gap-0.5 rounded-full border bg-soft p-0.5 compact:ml-0"
>
  <legend class="sr-only">Appearance</legend>
  {#each choices as { mode, icon: Icon }}
    <label
      class={[
        'relative grid size-7 cursor-pointer place-items-center rounded-full text-muted-foreground hover:text-foreground has-checked:bg-background has-checked:text-foreground has-checked:shadow-sm has-checked:ring-1',
        'has-checked:ring-border forced-colors:has-checked:outline',
        'has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-action'
      ]}
      title={'Use ' + mode + ' theme'}
    >
      <input
        type="radio"
        name="theme"
        value={mode}
        class="sr-only"
        checked={selected === mode}
        onchange={() => select(mode)}
      />
      <Icon size={16} strokeWidth={1.8} />
      <span class="sr-only">Use {mode} theme</span>
    </label>
  {/each}
</fieldset>
