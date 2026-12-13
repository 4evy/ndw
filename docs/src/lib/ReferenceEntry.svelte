<script lang="ts">
  import { ChevronRight, Link } from '@lucide/svelte';
  import nix from 'simple-icons/icons/nixos.svg?url';
  import { optionURL, type IndexedOption } from './options';
  import { bounds, exampleChoices, exampleCode, valueType } from './examples';
  import Copy from './Copy.svelte';

  let {
    option,
    catalog,
    expanded
  }: {
    option: IndexedOption;
    catalog: boolean;
    expanded: boolean;
  } = $props();

  const id = $props.id();
  const parts = $derived(option.parts);
  const title = $derived(catalog && parts.at(-1));
  let open = $derived(expanded);
  const choices = $derived(exampleChoices(option));
  const range = $derived(bounds(option));
  let selected = $state('');
  const value = $derived(selected || option.example || '');
  const example = $derived(exampleCode(option, value));
  const paragraphs = $derived(
    (option.description ?? '')
      .split('\n')
      .slice(parts.length ? 1 : 0)
      .join('\n')
      .trim()
      .replace(/\{[a-z]+\}(?=`)/g, '')
      .split(/\n{2,}/)
      .map((p) => p.replace(/\n/g, ' '))
  );
  const summary = $derived(
    parts.length ? parts.join(' › ') : paragraphs[0].replaceAll('`', '')
  );
  const kind = $derived.by(() => {
    const type = valueType(option).replace(/^\(+/, '');
    if (type.startsWith('boolean or a shortcut')) return 'shortcut';
    if (type.startsWith('boolean')) return 'boolean';
    if (type.startsWith('one of ') || type.startsWith('value '))
      return 'choice';
    if (type.startsWith('list of')) return 'list';
    if (type.includes('attribute set')) return 'set';
    if (type.includes('submodule')) return 'submodule';
    if (type.includes('floating point')) return 'number';
    if (type.includes('integer')) return 'integer';
    if (type.includes('string')) return 'string';
    if (type.includes('path')) return 'path';
    return type.length < 24 ? type : 'config';
  });
  const shortDefault = $derived(
    option.default &&
      option.default.length < 30 &&
      !option.default.includes('\n') &&
      option.default !== 'null'
  );
</script>

{#snippet name(secondary = false)}
  <code
    class={secondary
      ? 'mt-1 hidden text-xs text-muted-foreground compact:block'
      : 'min-w-0 text-[0.8125rem] font-medium text-body compact:text-sm'}
  >
    {#each option.nameParts as part, index}{#if index}.<wbr />{/if}<span
        class="last:font-semibold last:text-foreground group-hover/heading:last:text-action group-open:last:text-action"
      >
        {part}
      </span>{/each}
  </code>
{/snippet}

<li
  class="relative border-b px-2 wrap-anywhere transition-colors hover:bg-soft/60 has-open:bg-soft/60 has-open:shadow-[inset_2px_0_var(--color-brand)] compact:px-3"
>
  <details bind:open class="group text-[0.9375rem] open:pb-5 compact:pl-6.5">
    <summary
      class="group/heading flex gap-2.5 py-4.5 pr-10 leading-snug compact:-ml-6.5"
    >
      <ChevronRight
        class="mt-0.5 shrink-0 text-muted-foreground group-open:rotate-90 group-open:text-action"
        size={16}
      />
      <span class="min-w-0 flex-1">
        <span class="flex flex-wrap items-center gap-x-2.5 gap-y-1">
          {#if title}<strong
              class="text-base font-semibold tracking-tight group-open:text-action group-hover/heading:text-action"
            >
              {title}
            </strong>{:else}{@render name()}{/if}
          <span
            class="kind rounded bg-current/10 px-1.5 font-mono text-xs leading-5 font-medium text-muted-foreground"
            data-kind={kind}
          >
            {kind}
          </span>
          {#if option.readOnly}<span class="text-xs text-muted-foreground">
              Read only
            </span>
          {:else if shortDefault && !open}<span
              class="text-xs text-muted-foreground"
            >
              Default <code class="text-body">{option.default}</code>
            </span>{/if}
        </span>
        {#if title}
          <span class="mt-1 block text-sm text-muted-foreground">
            {parts.slice(0, -1).join('  ›  ')}
          </span>
          {#if !open}{@render name(true)}{/if}
        {:else if !open}
          <span class="mt-1 line-clamp-2 text-sm text-muted-foreground">
            {summary}
          </span>
        {/if}
      </span>
    </summary>
    {#if open}
      {#if value || option.readOnly}
        <figure class="mt-0 mb-3.5">
          <figcaption class="font-sans font-medium">
            <span
              class="nix hidden sm:block"
              style:mask-image={'url("' + nix + '")'}
            ></span>
            <span class="mr-auto">
              {option.readOnly ? 'Read the value in Nix' : 'Nix example'}
            </span>
            {#if choices.length > 1 && choices.includes(value)}
              <select
                class="min-w-0 max-w-[46%] truncate rounded-md border border-input bg-background px-1.5 py-1"
                aria-label={'Example value for ' + option.name}
                {value}
                onchange={(e) => (selected = e.currentTarget.value)}
              >
                {#each choices as choice}
                  <option value={choice}>
                    {choice.replace(/^"|"$/g, '')}
                  </option>
                {/each}
              </select>
            {:else if range}
              <input
                type="range"
                {id}
                class="min-h-6 w-[min(30%,164px)] min-w-0 cursor-pointer accent-action"
                min={range.min}
                max={range.max}
                step={range.integer ? 1 : 0.001}
                aria-label={'Example value for ' + option.name}
                {value}
                oninput={(e) => (selected = e.currentTarget.value)}
              />
              <output for={id} class="font-mono text-xs tabular-nums">
                {value}
              </output>
            {/if}
            <Copy label={'Copy example for ' + option.name} value={example} />
          </figcaption>
          <pre class="whitespace-pre-wrap wrap-anywhere"><code
              >{#each example.split(/("(?:[^"\\]|\\.)*"|\b(?:true|false|-?\d+(?:\.\d+)?)\b)/g) as token, i}{#if i % 2}<span
                    class={token.startsWith('"')
                      ? 'text-[light-dark(#08685d,#81dbc7)]'
                      : 'text-action'}>{token}</span
                  >{:else}{#each token.split('.') as part, index}{#if index}.<wbr
                      />{/if}{part}{/each}{/if}{/each}</code
            ></pre>
        </figure>
      {/if}
      {#if !title && parts.length}<span
          class="mt-1 block text-sm text-muted-foreground"
        >
          {summary}
        </span>{/if}
      {#each paragraphs as paragraph}
        {#if paragraph}
          <p class="description">
            {#each paragraph.split('`') as part, index}{#if index % 2}<code>
                  {part}
                </code>{:else}{part}{/if}{/each}
          </p>
        {/if}
      {/each}
      <dl
        class="mt-3.5 grid grid-cols-1 gap-x-4.5 gap-y-1.5 border-t py-3.5 text-[0.8125rem] compact:grid-cols-[auto_minmax(0,1fr)] compact:gap-y-2.5 [&_dt]:font-medium [&_dt]:text-muted-foreground [&_dd]:font-mono [&_dd]:whitespace-pre-wrap"
      >
        <dt>Type</dt>
        <dd>
          {#if option.type.length > 220}
            <details>
              <summary class="font-sans text-action">
                Show type and all values
              </summary>
              {option.type}
            </details>
          {:else}
            {option.type}
          {/if}
        </dd>
        {#if option.default != null}
          <dt>Default</dt>
          <dd>{option.default.trimEnd()}</dd>
        {/if}
      </dl>
      <a
        class="inline-flex min-h-6 items-center gap-1.5 text-sm font-medium text-muted-foreground hover:text-action"
        aria-label={'Permalink to ' + option.name}
        href={optionURL(option)}
      >
        <Link size={14} />Permalink
      </a>
    {/if}
  </details>
  <Copy
    class="absolute top-3 right-1 text-muted-foreground compact:right-2"
    label={'Copy option name ' + option.name}
    value={option.name}
  />
</li>

<style>
  .kind[data-kind='boolean'] {
    color: light-dark(#08705e, #68d7bd);
  }
  .kind[data-kind='choice'],
  .kind[data-kind='shortcut'] {
    color: light-dark(#7041b5, #c5a5ff);
  }
  .kind[data-kind='integer'],
  .kind[data-kind='number'] {
    color: light-dark(#965007, #ffbc7d);
  }
  .kind[data-kind='set'],
  .kind[data-kind='list'],
  .kind[data-kind='submodule'] {
    color: light-dark(#315dad, #95baff);
  }
</style>
