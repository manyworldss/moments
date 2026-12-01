import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [react()],
  server: {
    // data/moments.json lives one level up, outside web/
    fs: { allow: ['..'] },
    host: true,
    // Same as the Caddyfile: a fresh Deezer preview link for a track.
    proxy: {
      '/deezer/track': {
        target: 'https://api.deezer.com',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/deezer/, ''),
      },
    },
  },
  build: {
    rollupOptions: {
      input: {
        main: 'index.html',
        design: 'design.html',
      },
    },
  },
})
