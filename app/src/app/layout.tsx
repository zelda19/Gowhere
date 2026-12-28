import "leaflet/dist/leaflet.css";
import type { Metadata, Viewport } from "next";
import "@fontsource-variable/fraunces";
import "@fontsource-variable/plus-jakarta-sans";
import "./globals.css";

export const viewport: Viewport = { viewportFit: "cover", themeColor: "#faf8f4" };

const title = "GoWhere — For indecisive eats & trips";
const description = "Save spots you want to try, map where you've eaten, spin solo, or vote live with friends. Zero login needed.";

export const metadata: Metadata = {
  title,
  description,
  appleWebApp: { capable: true, statusBarStyle: "default", title: "GoWhere" },
  icons: { icon: "/icon-192.png", apple: "/apple-touch-icon.png" },
  openGraph: { title, description, type: "website" },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en">
      <body className="min-h-screen antialiased">
        {children}
      </body>
    </html>
  );
}
