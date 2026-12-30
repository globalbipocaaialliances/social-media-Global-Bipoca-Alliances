export default function MigrationStatusPage() {
  return (
    <main style={{ maxWidth: 760, margin: "12vh auto", padding: 24, lineHeight: 1.6 }}>
      <h1>Global Bipoca Alliances</h1>
      <p>Socle technique Next.js + Supabase en préparation.</p>
      <p>
        L’interface historique et son backend Google Apps Script restent la référence
        active. Le basculement RPC est volontairement désactivé tant que les actions
        métier n’ont pas été migrées et testées.
      </p>
      <p>État API : <a href="/api/health">vérifier le service</a>.</p>
    </main>
  );
}
