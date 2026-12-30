"use client";

import { FormEvent, useEffect, useState } from "react";
import type { AuthChangeEvent, Session, User } from "@supabase/supabase-js";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";

type SessionUser = { email?: string };

const modules = [
  ["Communauté", "Groupes, publications, réactions et modération"],
  ["Messagerie", "Conversations privées et contact administration"],
  ["Événements", "Calendrier, inscriptions et participants"],
  ["Sondages", "Consultations, votes et résultats"],
  ["Opportunités", "Emploi, formation et bénévolat"],
  ["Engagement", "Heures de volontariat et certificats"],
  ["Ressources", "Documents et bibliothèque partagée"],
  ["Administration", "Membres, paramètres et rapports"],
];

export default function HomePage() {
  const [email, setEmail] = useState("");
  const [code, setCode] = useState("");
  const [user, setUser] = useState<SessionUser | null>(null);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState("");
  const [sent, setSent] = useState(false);
  const supabase = createSupabaseBrowserClient();

  useEffect(() => {
    supabase.auth.getUser().then(({ data }: { data: { user: User | null } }) => {
      if (data.user) setUser({ email: data.user.email });
    });
    const { data } = supabase.auth.onAuthStateChange(
      (_event: AuthChangeEvent, session: Session | null) => {
        setUser(session?.user ? { email: session.user.email } : null);
      },
    );
    return () => data.subscription.unsubscribe();
  }, [supabase]);

  async function sendCode(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true); setNotice("");
    const { error } = await supabase.auth.signInWithOtp({
      email: email.trim().toLowerCase(),
      options: { shouldCreateUser: false },
    });
    setBusy(false);
    if (error) setNotice(error.message);
    else { setSent(true); setNotice("Code envoyé. Vérifiez votre boîte e-mail."); }
  }

  async function verifyCode(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true); setNotice("");
    const { error } = await supabase.auth.verifyOtp({
      email: email.trim().toLowerCase(), token: code.trim(), type: "email",
    });
    setBusy(false);
    if (error) setNotice(error.message);
    else setNotice("Connexion réussie.");
  }

  async function logout() {
    setBusy(true);
    await supabase.auth.signOut();
    setUser(null); setSent(false); setCode(""); setBusy(false);
  }

  return (
    <main className="min-h-screen bg-[#eef4f5] text-[#102b31]">
      <header className="sticky top-0 z-10 border-b border-[#dce7e9] bg-white/95 px-5 py-4 backdrop-blur">
        <div className="mx-auto flex max-w-6xl items-center justify-between gap-4">
          <div className="flex items-center gap-3">
            <div className="grid h-11 w-11 place-items-center rounded-xl bg-[#087d82] text-lg font-black text-white">GBA</div>
            <div><div className="font-bold">GLOBAL BIPOCA ALLIANCES</div><div className="text-xs text-slate-500">Plateforme communautaire internationale</div></div>
          </div>
          {user && <button onClick={logout} disabled={busy} className="rounded-lg border px-4 py-2 text-sm hover:bg-slate-50">Déconnexion</button>}
        </div>
      </header>

      <div className="mx-auto max-w-6xl px-5 py-10">
        {!user ? (
          <section className="mx-auto grid max-w-5xl overflow-hidden rounded-3xl bg-white shadow-sm md:grid-cols-2">
            <div className="bg-gradient-to-br from-[#075a60] to-[#0a8588] p-9 text-white md:p-12">
              <div className="mb-8 inline-flex rounded-full border border-white/30 px-3 py-1 text-xs">Nouvelle infrastructure</div>
              <h1 className="text-4xl font-bold leading-tight">Connecter les talents. Renforcer les communautés.</h1>
              <p className="mt-5 max-w-md leading-7 text-white/85">Un espace commun pour les membres, les groupes, les projets et les initiatives de Global Bipoca Alliances.</p>
              <div className="mt-12 text-sm text-white/70">Accès sécurisé par code e-mail Supabase.</div>
            </div>
            <div className="p-8 md:p-12">
              <h2 className="text-2xl font-bold">Accéder à mon compte</h2>
              <p className="mt-2 text-sm text-slate-500">Utilisez l’adresse e-mail déjà associée à votre compte.</p>
              <form onSubmit={sent ? verifyCode : sendCode} className="mt-8 space-y-4">
                <label className="block text-sm font-semibold">Adresse e-mail
                  <input required type="email" autoComplete="email" value={email} onChange={e=>setEmail(e.target.value)} disabled={sent} className="mt-2 w-full rounded-xl border border-slate-300 px-4 py-3 font-normal outline-none focus:border-[#087d82]" placeholder="nom@exemple.com"/>
                </label>
                {sent && <label className="block text-sm font-semibold">Code reçu par e-mail
                  <input required inputMode="numeric" autoComplete="one-time-code" value={code} onChange={e=>setCode(e.target.value)} className="mt-2 w-full rounded-xl border border-slate-300 px-4 py-3 font-normal tracking-[.3em] outline-none focus:border-[#087d82]" placeholder="Code de vérification"/>
                </label>}
                <button disabled={busy} className="w-full rounded-xl bg-[#087d82] px-4 py-3 font-semibold text-white hover:bg-[#075a60] disabled:opacity-50">{busy ? "Veuillez patienter…" : sent ? "Vérifier le code" : "Recevoir un code de connexion"}</button>
                {sent && <button type="button" onClick={()=>{setSent(false);setCode("");setNotice("");}} className="w-full rounded-xl border px-4 py-3 text-sm">Changer d’adresse e-mail</button>}
              </form>
              {notice && <p role="status" className="mt-5 rounded-xl bg-slate-50 p-3 text-sm">{notice}</p>}
              <p className="mt-8 text-xs leading-5 text-slate-500">Les nouveaux comptes et les invitations sont gérés par l’administration. Si votre compte n’est pas encore activé, contactez un administrateur.</p>
            </div>
          </section>
        ) : (
          <>
            <section className="rounded-3xl bg-gradient-to-r from-[#075a60] to-[#0a8588] p-8 text-white md:p-10">
              <p className="text-sm text-white/75">Espace membre</p>
              <h1 className="mt-2 text-3xl font-bold">Bienvenue sur Global Bipoca Alliances</h1>
              <p className="mt-3 text-white/85">{user.email}</p>
              <p className="mt-6 max-w-2xl text-sm leading-6 text-white/80">Votre authentification Supabase est active. Les modules ci-dessous représentent le périmètre fonctionnel en cours de raccordement à la nouvelle base relationnelle.</p>
            </section>
            <section className="mt-8">
              <h2 className="text-xl font-bold">Modules de la plateforme</h2>
              <div className="mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
                {modules.map(([name, description])=><article key={name} className="rounded-2xl border border-[#dce7e9] bg-white p-5"><div className="font-bold">{name}</div><p className="mt-2 text-sm leading-6 text-slate-500">{description}</p><span className="mt-5 inline-block rounded-full bg-amber-50 px-3 py-1 text-xs text-amber-800">Raccordement en cours</span></article>)}
              </div>
            </section>
          </>
        )}
        <footer className="mt-12 border-t border-[#dce7e9] py-6 text-center text-xs text-slate-500">Global Bipoca Alliances · Nouvelle plateforme Next.js / Supabase</footer>
      </div>
    </main>
  );
}
