import type { Config } from 'tailwindcss';

const config: Config = {
  content: ['./app/**/*.{ts,tsx}', './components/**/*.{ts,tsx}', './lib/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        // Light-blue theme (key names kept so components don't change)
        tally: {
          green: '#2B6CB0', // primary blue: header, buttons, headings
          dark: '#1E4E8C',
          light: '#3D82C9',
          cream: '#F2F8FF', // workspace background
          mint: '#E1EEFC', // table header / soft fill
          gold: '#CDE5FF', // active row / highlight
          border: '#A8C7EA',
        },
      },
      fontFamily: {
        sans: ['"Segoe UI"', '"Nirmala UI"', '"Noto Sans Devanagari"', 'Mangal', 'Roboto', 'system-ui', 'sans-serif'],
        mono: ['Consolas', '"Roboto Mono"', 'ui-monospace', 'monospace'],
      },
    },
  },
  plugins: [],
};

export default config;
