import { NextResponse } from "next/server";

export const dynamic = "force-dynamic";

export async function GET() {
  const configured = Boolean(
    process.env.NEXT_PUBLIC_SUPABASE_URL &&
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY
  );

  return NextResponse.json(
    {
      ok: true,
      service: "global-bipoca-api",
      supabaseConfigured: configured,
      rpcCutoverEnabled: false,
    },
    { headers: { "Cache-Control": "no-store" } }
  );
}
