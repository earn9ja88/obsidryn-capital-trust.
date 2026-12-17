import "./globals.css";
import type { Metadata } from "next";
export const metadata: Metadata = { title: "OBSIDRYN CAPITAL TRUST | Test Portal", description: "Secure customer and administration test workspace for OBSIDRYN CAPITAL TRUST." };
export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) { return <html lang="en"><body>{children}</body></html>; }