import typography from "@tailwindcss/typography";

/** @type {import('tailwindcss').Config} */
export default {
  content: ["./index.html", "./src/**/*.{ts,tsx}", "../../platform/web/src/pages/Clips.tsx"],
  darkMode: "class",
  theme: {
    extend: {
      fontFamily: {
        sans: ['"Inter Variable"', "Inter", "system-ui", "-apple-system", "Segoe UI", "sans-serif"],
        mono: ['"JetBrains Mono"', "ui-monospace", "Cascadia Code", "Consolas", "monospace"],
      },
      // The logo's colors (devloop/brand/logo.png): purple #400351, yellow #fdc500, orange #ff6b00.
      // "indigo" is the app's accent everywhere, so it becomes the logo's purple.
      colors: {
        indigo: {
          50: "#faf3fc",
          100: "#f2e2f7",
          200: "#e4c4ee",
          300: "#cf98e0",
          400: "#b465cc",
          500: "#973eb2",
          600: "#7a2896",
          700: "#611e78",
          800: "#4c165f",
          900: "#400351",
          950: "#26022f",
        },
        brand: { purple: "#400351", yellow: "#fdc500", orange: "#ff6b00" },
      },
      boxShadow: {
        card: "0 1px 2px 0 rgb(16 24 40 / 0.04), 0 1px 3px 0 rgb(16 24 40 / 0.06)",
      },
    },
  },
  plugins: [typography],
};
