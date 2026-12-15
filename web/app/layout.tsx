import "./globals.css";
export const metadata = {
  title: "HydroSafe Mini • Monitor air",
  description: "Pemantauan tangki dan kendali pompa HydroSafe Mini",
  icons: { icon: "/favicon.svg" },
};
export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="id">
      <body>{children}</body>
    </html>
  );
}
