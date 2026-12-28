import { NextResponse } from "next/server";
import { getSupabaseAdmin } from "@/lib/supabase/admin";
import { broadcastWorkspaceUpdated } from "@/lib/supabase/broadcast";
import { isUuid, isValidShareCode } from "@/lib/share-code";
import {
  assertMemberInWorkspace,
  getWorkspaceByShareCode,
} from "@/lib/workspace-data";

export async function PATCH(
  request: Request,
  context: { params: Promise<{ share_code: string; id: string }> }
) {
  try {
    const { share_code: shareCode, id: outingId } = await context.params;
    if (!isValidShareCode(shareCode) || !isUuid(outingId)) {
      return NextResponse.json(
        { error: "Invalid workspace code or outing ID." },
        { status: 400 }
      );
    }

    const workspace = await getWorkspaceByShareCode(shareCode);
    if (!workspace) {
      return NextResponse.json(
        { error: "Workspace not found." },
        { status: 404 }
      );
    }

    const body = (await request.json().catch(() => null)) as Record<
      string,
      unknown
    > | null;
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return NextResponse.json(
        { error: "Expected a JSON object." },
        { status: 400 }
      );
    }

    const memberId = typeof body.member_id === "string" ? body.member_id : "";
    if (!isUuid(memberId)) {
      return NextResponse.json(
        { error: "Valid member_id is required." },
        { status: 400 }
      );
    }

    if (!(await assertMemberInWorkspace(workspace.id, memberId))) {
      return NextResponse.json(
        { error: "Member does not belong to this workspace." },
        { status: 403 }
      );
    }

    const supabase = getSupabaseAdmin();
    const updates: Record<string, unknown> = {};

    if (body.status !== undefined) {
      if (
        body.status !== "open" &&
        body.status !== "locked" &&
        body.status !== "done"
      ) {
        return NextResponse.json(
          { error: "status must be 'open', 'locked', or 'done'." },
          { status: 400 }
        );
      }
      updates.status = body.status;
    }

    if (body.winner_place_id !== undefined) {
      if (body.winner_place_id === null) {
        updates.winner_place_id = null;
      } else if (
        typeof body.winner_place_id === "string" &&
        isUuid(body.winner_place_id)
      ) {
        const [{ data: existingOuting, error: existingErr }, { data: place, error: placeError }] =
          await Promise.all([
            supabase
              .from("outings")
              .select("id, board_mode")
              .eq("id", outingId)
              .eq("workspace_id", workspace.id)
              .maybeSingle(),
            supabase
              .from("places")
              .select("id, board_mode")
              .eq("id", body.winner_place_id)
              .eq("workspace_id", workspace.id)
              .maybeSingle(),
          ]);
        if (existingErr) throw existingErr;
        if (placeError) throw placeError;
        if (!existingOuting) {
          return NextResponse.json({ error: "Outing not found." }, { status: 404 });
        }
        if (!place) {
          return NextResponse.json(
            { error: "Winner place not found in this workspace." },
            { status: 404 }
          );
        }
        if (place.board_mode !== existingOuting.board_mode) {
          return NextResponse.json(
            { error: "Winner place mode does not match this outing." },
            { status: 400 }
          );
        }
        updates.winner_place_id = body.winner_place_id;
      } else {
        return NextResponse.json(
          { error: "winner_place_id must be a valid UUID or null." },
          { status: 400 }
        );
      }
    }

    if (Object.keys(updates).length === 0) {
      return NextResponse.json(
        { error: "No fields provided to update." },
        { status: 400 }
      );
    }

    const { data: outing, error } = await supabase
      .from("outings")
      .update(updates)
      .eq("id", outingId)
      .eq("workspace_id", workspace.id)
      .select(
        "id, workspace_id, board_mode, title, status, anchor_label, anchor_lat, anchor_lng, max_votes_per_member, winner_place_id, planned_date, created_at"
      )
      .maybeSingle();

    if (error) throw error;
    if (!outing) {
      return NextResponse.json({ error: "Outing not found." }, { status: 404 });
    }

    await broadcastWorkspaceUpdated(shareCode, "outing-updated");
    return NextResponse.json({ outing });
  } catch (err) {
    console.error(
      "PATCH /api/workspaces/[share_code]/outings/[id] failed:",
      err
    );
    return NextResponse.json(
      { error: "Failed to update outing." },
      { status: 500 }
    );
  }
}
