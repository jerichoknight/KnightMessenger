import './globals.css'

export const metadata = {
  title: 'Sipher Connect',
  description: 'Group chat with Supabase and Next.js',
}

export default function RootLayout({
  children,
}: {
  children: React.ReactNode
}) {
  return (
    <html lang="en">
      <body className="min-h-screen antialiased">{children}</body>
    </html>
  )
}
