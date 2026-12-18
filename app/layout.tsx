import type { Metadata, Viewport } from "next";
import WebMCP from "@/lib/webmcp";
import "./globals.css";

export const metadata: Metadata = {
  metadataBase: new URL("https://sighting.jaybulb.com"),
  manifest: "/manifest.webmanifest",
  alternates: { canonical: "./" },
  title: "Sighting",
  description: "Post and find lost or found pets in your area",
  openGraph: {
    type: "website",
    siteName: "Sighting",
    title: "Sighting",
    description: "Post and find lost or found pets in your area",
    url: "https://sighting.jaybulb.com",
    images: [{ url: "/landing/og.jpg", width: 1200, height: 630 }],
  },
  twitter: { card: "summary_large_image" },
};

export const viewport: Viewport = {
  themeColor: [
    { media: "(prefers-color-scheme: light)", color: "#ffffff" },
    { media: "(prefers-color-scheme: dark)", color: "#0f1012" },
  ],
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="en"
      className="h-full antialiased"
    >
      <body className="min-h-full flex flex-col">
        <script dangerouslySetInnerHTML={{ __html: "if(location.hostname==='pets.jaybulb.com')location.replace('https://sighting.jaybulb.com'+location.pathname+location.search+location.hash)" }} />
        <WebMCP />
        {children}
        <script dangerouslySetInnerHTML={{ __html: "if('serviceWorker' in navigator)addEventListener('load',()=>navigator.serviceWorker.register('/sw.js'))" }} />
      </body>
    </html>
  );
}
