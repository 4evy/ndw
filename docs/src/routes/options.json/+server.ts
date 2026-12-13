import { withExamples } from '#lib/server/examples.ts';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';

export const prerender = true;

export function GET() {
  const expression = readFileSync('options.nix', 'utf8');
  const data = execFileSync(
    'nix',
    [
      'eval',
      '--json',
      '--no-write-lock-file',
      '..#lib.darwin',
      '--apply',
      expression
    ],
    { encoding: 'utf8', maxBuffer: 8 * 1024 * 1024 }
  );

  return Response.json(withExamples(JSON.parse(data)));
}
