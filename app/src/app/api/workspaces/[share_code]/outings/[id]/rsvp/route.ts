import { NextResponse } from "next/server";
import { getSupabaseAdmin } from "@/lib/supabase/admin";
import { broadcastWorkspaceUpdated } from "@/lib/supabase/broadcast";
import { isUuid, isValidShareCode } from "@/lib/share-code";
import {
  assertMemberInWorkspace,
  getWorkspaceByShareCode,
} from "@/lib/workspace-data";

export async function PUT(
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

    const status = body.status;
    if (status !== "going" && status !== "maybe" && status !== "out") {
      return NextResponse.json(
        { error: "status must be 'going', 'maybe', or 'out'." },
        { status: 400 }
      );
    }

    let maxBudgetTier: number | null = null;
    if (
      body.max_budget_tier !== null &&
      body.max_budget_tier !== undefined &&
      body.max_budget_tier !== ""
    ) {
      const parsed = Number(body.max_budget_tier);
      if (!Number.isInteger(parsed) || parsed < 1 || parsed > 4) {
        return NextResponse.json(
          { error: "max_budget_tier must be an integer between 1 and 4." },
          { status: 400 }
        );
      }
      maxBudgetTier = parsed;
    }

    const dietaryNote =
      typeof body.dietary_note === "string" && body.dietary_note.trim()
        ? body.dietary_note.trim().slice(0, 200)
        : null;

    const supabase = getSupabaseAdmin();
    const { data: outing, error: outingError } = await supabase
      .from("outings")
      .select("id")
      .eq("id", outingId)
      .eq("workspace_id", workspace.id)
      .maybeSingle();

    if (outingError) throw outingError;
    if (!outing) {
      return NextResponse.json({ error: "Outing not found." }, { status: 404 });
    }

    const { data: rsvp, error } = await supabase
      .from("rsvps")
      .upsert({
        outing_id: outingId,
        member_id: memberId,
        status,
        max_budget_tier: maxBudgetTier,
        dietary_note: dietaryNote,
      })
      .select("outing_id, member_id, status, max_budget_tier, dietary_note")
      .single();

    if (error) throw error;

    await broadcastWorkspaceUpdated(shareCode, "rsvp-updated");
    return NextResponse.json({ rsvp });
  } catch (err) {
    console.error(
      "PUT /api/workspaces/[share_code]/outings/[id]/rsvp failed:",
      err
    );
    return NextResponse.json(
      { error: "Failed to save RSVP." },
      { status: 500 }
    );
  }
}
