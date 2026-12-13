import { writeFileSync } from 'node:fs';
import { siNixos } from 'simple-icons';

const logo = `<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 24 24" role="img">
  <title>ndw</title>
  <style>
    @media (prefers-color-scheme: dark) {
      path { fill: #ff8248 }
    }
  </style>
  <path fill="#ee5419" d="${siNixos.path}"/>
</svg>
`;

writeFileSync(new URL('../../.github/logo.svg', import.meta.url), logo);
