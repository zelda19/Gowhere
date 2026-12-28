import { NextResponse } from "next/server";
import { getSupabaseAdmin } from "@/lib/supabase/admin";
import { broadcastWorkspaceUpdated } from "@/lib/supabase/broadcast";
import { isValidShareCode } from "@/lib/share-code";
import { getWorkspaceByShareCode } from "@/lib/workspace-data";
import { pickAvatarColor } from "@/lib/constants";

export async function POST(
  request: Request,
  context: { params: Promise<{ share_code: string }> }
) {
  try {
    const { share_code: shareCode } = await context.params;
    if (!isValidShareCode(shareCode)) {
      return NextResponse.json(
        { error: "Invalid workspace code." },
        { status: 400 }
      );
    }

    const body = await request.json().catch(() => null);
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return NextResponse.json({ error: "Expected a JSON object." }, { status: 400 });
    }
    const workspace = await getWorkspaceByShareCode(shareCode);
    if (!workspace) {
      return NextResponse.json(
        { error: "Workspace not found." },
        { status: 404 }
      );
    }

    const displayName =
      typeof body.displayName === "string" ? body.displayName.trim() : "";

    if (displayName.length < 1 || displayName.length > 40) {
      return NextResponse.json(
        { error: "Name must be between 1 and 40 characters." },
        { status: 400 }
      );
    }

    const supabase = getSupabaseAdmin();
    const { data: member, error } = await supabase
      .from("members")
      .insert({
        workspace_id: workspace.id,
        display_name: displayName,
        avatar_color: pickAvatarColor(displayName),
      })
      .select("id, workspace_id, display_name, avatar_color, created_at")
      .single();

    if (error) {
      if (error.code === "23505") {
        return NextResponse.json(
          { error: "That name is already taken. Tap your chip above." },
          { status: 409 }
        );
      }
      throw error;
    }

    await broadcastWorkspaceUpdated(shareCode, "member-joined");
    return NextResponse.json({ member }, { status: 201 });
  } catch (err) {
    console.error("POST /api/workspaces/[share_code]/members failed:", err);
    return NextResponse.json(
      { error: "Failed to join workspace." },
      { status: 500 }
    );
  }
}
