import { parseVisitDetails, VISIT_COLUMNS } from "@/lib/visit-fields";
import { NextResponse } from "next/server";
import { getSupabaseAdmin } from "@/lib/supabase/admin";
import { broadcastWorkspaceUpdated } from "@/lib/supabase/broadcast";
import { isUuid, isValidShareCode } from "@/lib/share-code";
import { assertMemberInWorkspace, getWorkspaceByShareCode } from "@/lib/workspace-data";

export async function POST(request: Request, context: { params: Promise<{ share_code: string; id: string }> }) {
  const { share_code: shareCode, id } = await context.params;
  if (!isValidShareCode(shareCode) || !isUuid(id)) {
    return NextResponse.json({ error: "Invalid workspace code or place ID." }, { status: 400 });
  }

  const body = await request.json().catch(() => null);
  const memberId = body?.member_id;
  const visited = body?.visited;
  const rating = body?.rating;
  if (typeof memberId !== "string" || !isUuid(memberId) || typeof visited !== "boolean" ||
      (rating != null && (!Number.isInteger(rating) || rating < 1 || rating > 5))) {
    return NextResponse.json({ error: "A valid member_id, visited boolean, and optional rating from 1 to 5 are required." }, { status: 400 });
  }

  const details = parseVisitDetails(body);
  if (typeof details === "string") return NextResponse.json({ error: details }, { status: 400 });

  try {
    const workspace = await getWorkspaceByShareCode(shareCode);
    if (!workspace) return NextResponse.json({ error: "Workspace not found." }, { status: 404 });
    if (!(await assertMemberInWorkspace(workspace.id, memberId))) {
      return NextResponse.json({ error: "Member does not belong to this workspace." }, { status: 403 });
    }

    const db = getSupabaseAdmin();
    const { data: place, error: placeError } = await db.from("places").select("id")
      .eq("workspace_id", workspace.id).eq("id", id).maybeSingle();
    if (placeError) throw placeError;
    if (!place) return NextResponse.json({ error: "Place not found." }, { status: 404 });

    if (visited) {
      const { data: visit, error } = await db.from("place_visits")
        .upsert({ place_id: id, member_id: memberId, ...details, ...(rating === undefined ? {} : { rating }) })
        .select(VISIT_COLUMNS).single();
      if (error) throw error;
      await broadcastWorkspaceUpdated(shareCode, "visit-updated");
      return NextResponse.json({ visit });
    }

    const { error } = await db.from("place_visits").delete().eq("place_id", id).eq("member_id", memberId);
    if (error) throw error;
    await broadcastWorkspaceUpdated(shareCode, "visit-removed");
    return NextResponse.json({ visit: null });
  } catch (error) {
    console.error("Failed to update place visit:", error);
    return NextResponse.json({ error: "Failed to update visit." }, { status: 500 });
  }
}
