import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Global Bipoca Alliances",
  description: "Migration technique vers Next.js et Supabase.",
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="fr">
      <body style={{ margin: 0, fontFamily: "Arial, sans-serif" }}>{children}</body>
    </html>
  );
}
