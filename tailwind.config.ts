import type { Config } from "tailwindcss";
const config: Config = { content: ["./app/**/*.{js,ts,jsx,tsx,mdx}"], theme: { extend: { colors: { bank: { obsidian: "#070B14", navy: "#0B1526", charcoal: "#111A2B", border: "#1E2D45", gold: "#C8A253", goldHover: "#D9B668", muted: "#94A3B8" } } } }, plugins: [] };
export default config;
