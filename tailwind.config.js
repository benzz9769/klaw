/** @type {import('tailwindcss').Config} */
module.exports = {
  content: ['./docs/index.html', './docs/assets/site.js'],
  theme: {
    extend: {
      colors: {
        ink: '#09090b',
        jade: '#74b58a',
        vermilion: '#e5533c',
        washi: '#f2ede2'
      },
      fontFamily: {
        sans: ['InterVariable', 'Inter', 'Anuphan', 'system-ui', 'sans-serif']
      }
    }
  },
  plugins: []
};
