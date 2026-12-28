import { NextResponse } from "next/server";
import { getSupabaseAdmin } from "@/lib/supabase/admin";
import { broadcastWorkspaceUpdated } from "@/lib/supabase/broadcast";
import { isUuid, isValidShareCode } from "@/lib/share-code";
import {
  assertMemberInWorkspace,
  getWorkspaceByShareCode,
} from "@/lib/workspace-data";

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

    const title = typeof body.title === "string" ? body.title.trim() : "";
    if (title.length < 1 || title.length > 100) {
      return NextResponse.json(
        { error: "Outing title must be between 1 and 100 characters." },
        { status: 400 }
      );
    }

    const boardMode = body.board_mode;
    if (boardMode !== "eat" && boardMode !== "trip") {
      return NextResponse.json(
        { error: "board_mode must be 'eat' or 'trip'." },
        { status: 400 }
      );
    }

    const maxVotesRaw =
      body.max_votes_per_member === undefined
        ? 3
        : Number(body.max_votes_per_member);
    if (
      !Number.isInteger(maxVotesRaw) ||
      maxVotesRaw < 1 ||
      maxVotesRaw > 20
    ) {
      return NextResponse.json(
        { error: "max_votes_per_member must be between 1 and 20." },
        { status: 400 }
      );
    }

    const anchorLabel =
      typeof body.anchor_label === "string" && body.anchor_label.trim()
        ? body.anchor_label.trim()
        : null;
    const anchorLat =
      typeof body.anchor_lat === "number" &&
      body.anchor_lat >= -90 &&
      body.anchor_lat <= 90
        ? body.anchor_lat
        : null;
    const anchorLng =
      typeof body.anchor_lng === "number" &&
      body.anchor_lng >= -180 &&
      body.anchor_lng <= 180
        ? body.anchor_lng
        : null;
    const plannedDate =
      typeof body.planned_date === "string" &&
      /^\d{4}-\d{2}-\d{2}$/.test(body.planned_date)
        ? body.planned_date
        : null;

    const supabase = getSupabaseAdmin();
    const { data: outing, error } = await supabase
      .from("outings")
      .insert({
        workspace_id: workspace.id,
        board_mode: boardMode,
        title,
        status: "open",
        anchor_label: anchorLabel,
        anchor_lat: anchorLat,
        anchor_lng: anchorLng,
        max_votes_per_member: maxVotesRaw,
        planned_date: plannedDate,
      })
      .select(
        "id, workspace_id, board_mode, title, status, anchor_label, anchor_lat, anchor_lng, max_votes_per_member, winner_place_id, planned_date, created_at"
      )
      .single();

    if (error) throw error;

    await broadcastWorkspaceUpdated(shareCode, "outing-created");
    return NextResponse.json({ outing }, { status: 201 });
  } catch (err) {
    console.error("POST /api/workspaces/[share_code]/outings failed:", err);
    return NextResponse.json(
      { error: "Failed to create outing." },
      { status: 500 }
    );
  }
}
