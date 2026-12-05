import { defineConfig } from 'vite';

export default defineConfig({
  root: 'web',
  // GitHub Pages servíruje projekt z podadresáře /parkovaci-simulator/
  base: '/parkovaci-simulator/',
  build: {
    outDir: '../dist',
    emptyOutDir: true,
  },
});
