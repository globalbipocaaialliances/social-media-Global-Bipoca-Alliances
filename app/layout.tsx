import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Global Bipoca Alliances",
  description: "Plateforme communautaire internationale Global Bipoca Alliances.",
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <html lang="fr"><body>{children}</body></html>;
}
