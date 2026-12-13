import { error } from '@sveltejs/kit';
import { createHighlighter } from 'shiki';
import { articles, samples } from '#lib/docs.ts';
import type { PageServerLoad } from './$types';

export const prerender = true;
export const trailingSlash = 'always';
export const entries = () => articles.map(({ slug }) => ({ slug }));

const themes = {
  light: 'github-light-high-contrast',
  dark: 'github-dark'
} as const;
const highlighter = createHighlighter({
  themes: Object.values(themes),
  langs: ['nix', 'shellscript']
});

export const load: PageServerLoad = async ({ params }) => {
  const index = articles.findIndex(({ slug }) => slug === (params.slug ?? ''));
  if (index < 0) error(404, 'Page not found');
  const shiki = await highlighter;
  const blocks = articles[index].sections
    .flatMap(({ body }) => body)
    .filter((block) => typeof block !== 'string');
  if (!articles[index].slug) blocks.push(...Object.values(samples));
  const excerpts = blocks.flatMap(({ title, excerpt }) =>
    excerpt ? [{ title, code: excerpt }] : []
  );

  const snippets = Object.fromEntries(
    [...blocks, ...excerpts].map(({ code, title }) => [
      code,
      shiki.codeToHtml(code, {
        lang: title === 'Terminal' ? 'shellscript' : 'nix',
        themes,
        defaultColor: 'light-dark()',
        rootStyle: false
      })
    ])
  );
  return { index, snippets };
};
