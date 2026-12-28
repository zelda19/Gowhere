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
    const placeId = typeof body.place_id === "string" ? body.place_id : "";
    if (!isUuid(memberId) || !isUuid(placeId)) {
      return NextResponse.json(
        { error: "Valid member_id and place_id are required." },
        { status: 400 }
      );
    }

    if (!(await assertMemberInWorkspace(workspace.id, memberId))) {
      return NextResponse.json(
        { error: "Member does not belong to this workspace." },
        { status: 403 }
      );
    }

    const voteType = body.vote_type;
    if (voteType !== "up" && voteType !== "veto" && voteType !== null) {
      return NextResponse.json(
        { error: "vote_type must be 'up', 'veto', or null." },
        { status: 400 }
      );
    }

    const supabase = getSupabaseAdmin();
    const [{ data: outing, error: outingError }, { data: place, error: placeError }] =
      await Promise.all([
        supabase
          .from("outings")
          .select("id, status, board_mode, max_votes_per_member")
          .eq("id", outingId)
          .eq("workspace_id", workspace.id)
          .maybeSingle(),
        supabase
          .from("places")
          .select("id, board_mode")
          .eq("id", placeId)
          .eq("workspace_id", workspace.id)
          .maybeSingle(),
      ]);

    if (outingError) throw outingError;
    if (placeError) throw placeError;
    if (!outing) {
      return NextResponse.json({ error: "Outing not found." }, { status: 404 });
    }
    if (!place) {
      return NextResponse.json({ error: "Place not found." }, { status: 404 });
    }
    if (place.board_mode !== outing.board_mode) {
      return NextResponse.json(
        { error: "Place mode does not match this outing." },
        { status: 400 }
      );
    }
    if (outing.status !== "open") {
      return NextResponse.json(
        { error: "Voting is closed for this outing." },
        { status: 400 }
      );
    }

    if (voteType === null) {
      const { error } = await supabase
        .from("votes")
        .delete()
        .eq("outing_id", outingId)
        .eq("place_id", placeId)
        .eq("member_id", memberId);
      if (error) throw error;

      await broadcastWorkspaceUpdated(shareCode, "vote-removed");
      return NextResponse.json({ vote: null });
    }

    if (voteType === "up") {
      const { data: existingVotes, error: countError } = await supabase
        .from("votes")
        .select("place_id")
        .eq("outing_id", outingId)
        .eq("member_id", memberId)
        .eq("vote_type", "up");

      if (countError) throw countError;
      const alreadyUpvoted = (existingVotes ?? []).some(
        (v) => v.place_id === placeId
      );
      if (
        !alreadyUpvoted &&
        (existingVotes ?? []).length >= outing.max_votes_per_member
      ) {
        return NextResponse.json(
          {
            error: `Vote limit reached (${outing.max_votes_per_member} max upvotes).`,
          },
          { status: 400 }
        );
      }
    }

    const { data: vote, error } = await supabase
      .from("votes")
      .upsert({
        outing_id: outingId,
        place_id: placeId,
        member_id: memberId,
        vote_type: voteType,
      })
      .select("outing_id, place_id, member_id, vote_type, created_at")
      .single();

    if (error) throw error;

    await broadcastWorkspaceUpdated(shareCode, "vote-updated");
    return NextResponse.json({ vote });
  } catch (err) {
    console.error(
      "POST /api/workspaces/[share_code]/outings/[id]/votes failed:",
      err
    );
    return NextResponse.json(
      { error: "Failed to save vote." },
      { status: 500 }
    );
  }
}
