import { NextResponse } from "next/server";
import { getSupabaseAdmin } from "@/lib/supabase/admin";
import { generateShareCode } from "@/lib/share-code";
import { pickAvatarColor } from "@/lib/constants";

export async function POST(request: Request) {
  try {
    const body = await request.json().catch(() => null);
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return NextResponse.json({ error: "Expected a JSON object." }, { status: 400 });
    }

    const name = typeof body.name === "string" ? body.name.trim() : "";
    const displayName =
      typeof body.displayName === "string" ? body.displayName.trim() : "";

    if (name.length < 1 || name.length > 80) {
      return NextResponse.json(
        { error: "Board name must be between 1 and 80 characters." },
        { status: 400 }
      );
    }

    if (displayName.length < 1 || displayName.length > 40) {
      return NextResponse.json(
        { error: "Your name must be between 1 and 40 characters." },
        { status: 400 }
      );
    }

    const supabase = getSupabaseAdmin();
    let workspace = null;

    for (let attempt = 0; attempt < 5; attempt += 1) {
      const shareCode = generateShareCode(11);
      const { data, error } = await supabase
        .from("workspaces")
        .insert({ name, share_code: shareCode })
        .select("id, name, share_code, created_at")
        .single();

      if (!error && data) {
        workspace = data;
        break;
      }

      if (error && error.code !== "23505") {
        throw error;
      }
    }

    if (!workspace) {
      return NextResponse.json(
        { error: "Could not generate a unique share code. Please try again." },
        { status: 500 }
      );
    }

    const { data: member, error: memberError } = await supabase
      .from("members")
      .insert({
        workspace_id: workspace.id,
        display_name: displayName,
        avatar_color: pickAvatarColor(displayName),
      })
      .select("id, workspace_id, display_name, avatar_color, created_at")
      .single();

    if (memberError) {
      await supabase.from("workspaces").delete().eq("id", workspace.id);
      throw memberError;
    }

    return NextResponse.json({ workspace, member }, { status: 201 });
  } catch (err) {
    console.error("POST /api/workspaces failed:", err);
    return NextResponse.json(
      { error: "Failed to create workspace." },
      { status: 500 }
    );
  }
}
