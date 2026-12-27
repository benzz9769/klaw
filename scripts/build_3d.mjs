// Bundle the live Three.js MacBook stage into one classic, minified script.
import { build } from 'esbuild';

await build({
  entryPoints: ['site-src/macbook3d.js'],
  bundle: true,
  minify: true,
  format: 'iife',
  globalName: 'Klaw3D',
  target: 'es2020',
  legalComments: 'inline',
  banner: { js: '/*! Klaw model stage — Three.js r188 (MIT), Meshopt decoder (MIT). */' },
  outfile: 'docs/assets/macbook3d.js'
});
