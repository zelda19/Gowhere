import { validatePlaceFields } from "@/lib/place-fields";
import { NextResponse } from "next/server";
import { getSupabaseAdmin } from "@/lib/supabase/admin";
import { broadcastWorkspaceUpdated } from "@/lib/supabase/broadcast";
import { isUuid, isValidShareCode } from "@/lib/share-code";
import {
  assertMemberInWorkspace,
  getWorkspaceByShareCode,
} from "@/lib/workspace-data";

function parseOptionalText(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : null;
}

function parseTags(value: unknown): string[] {
  if (!Array.isArray(value)) return [];
  const seen = new Set<string>();
  const out: string[] = [];
  for (const item of value) {
    if (typeof item !== "string") continue;
    const tag = item.trim().toLowerCase();
    if (!tag || seen.has(tag)) continue;
    seen.add(tag);
    out.push(tag);
  }
  return out.slice(0, 20);
}

export async function DELETE(
  request: Request,
  context: { params: Promise<{ share_code: string; id: string }> }
) {
  const { share_code: shareCode, id: placeId } = await context.params;
  const body = await request.json().catch(() => null);
  const memberId = body?.member_id;
  if (!isValidShareCode(shareCode) || !isUuid(placeId) ||
      typeof memberId !== "string" || !isUuid(memberId)) {
    return NextResponse.json({ error: "Invalid workspace, place or member." }, { status: 400 });
  }
  try {
    const workspace = await getWorkspaceByShareCode(shareCode);
    if (!workspace) return NextResponse.json({ error: "Workspace not found." }, { status: 404 });
    if (!(await assertMemberInWorkspace(workspace.id, memberId))) {
      return NextResponse.json({ error: "Member does not belong to this workspace." }, { status: 403 });
    }
    const { data, error } = await getSupabaseAdmin()
      .from("places")
      .delete()
      .eq("id", placeId)
      .eq("workspace_id", workspace.id)
      .select("id")
      .maybeSingle();
    if (error) throw error;
    if (!data) return NextResponse.json({ error: "Place not found." }, { status: 404 });
    await broadcastWorkspaceUpdated(shareCode, "place-deleted");
    return NextResponse.json({ deletedId: placeId });
  } catch (err) {
    console.error("Place deletion failed:", err);
    return NextResponse.json({ error: "Could not delete place." }, { status: 500 });
  }
}

export async function PATCH(
  request: Request,
  context: { params: Promise<{ share_code: string; id: string }> }
) {
  try {
    const { share_code: shareCode, id: placeId } = await context.params;
    if (!isValidShareCode(shareCode) || !isUuid(placeId)) {
      return NextResponse.json(
        { error: "Invalid workspace code or place ID." },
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

    const body = (await request.json().catch(() => null)) as Record<string, unknown> | null;
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return NextResponse.json({ error: "Expected a JSON object." }, { status: 400 });
    }
    const fieldError = validatePlaceFields(body);
    if (fieldError) return NextResponse.json({ error: fieldError }, { status: 400 });

    const memberId = typeof body.member_id === "string" ? body.member_id : "";
    if (!isUuid(memberId)) {
      return NextResponse.json(
        { error: "Valid member_id is required." },
        { status: 400 }
      );
    }

    const isMember = await assertMemberInWorkspace(workspace.id, memberId);
    if (!isMember) {
      return NextResponse.json(
        { error: "Member does not belong to this workspace." },
        { status: 403 }
      );
    }

    const updates: Record<string, unknown> = {};

    if (body.board_mode !== undefined) {
      if (body.board_mode !== "eat" && body.board_mode !== "trip") {
        return NextResponse.json(
          { error: "board_mode must be 'eat' or 'trip'." },
          { status: 400 }
        );
      }
      updates.board_mode = body.board_mode;
    }

    if (body.name !== undefined) {
      const name = typeof body.name === "string" ? body.name.trim() : "";
      if (name.length < 1 || name.length > 120) {
        return NextResponse.json(
          { error: "Place name must be between 1 and 120 characters." },
          { status: 400 }
        );
      }
      updates.name = name;
    }

    if (body.budget_tier !== undefined) {
      const tier = Number(body.budget_tier);
      if (!Number.isInteger(tier) || tier < 1 || tier > 4) {
        return NextResponse.json(
          { error: "budget_tier must be an integer between 1 and 4." },
          { status: 400 }
        );
      }
      updates.budget_tier = tier;
    }

    if (body.est_cost_php !== undefined) {
      if (body.est_cost_php === null || body.est_cost_php === "") {
        updates.est_cost_php = null;
      } else {
        const parsed = Number(body.est_cost_php);
        if (!Number.isInteger(parsed) || parsed < 0) {
          return NextResponse.json(
            { error: "est_cost_php must be a non-negative integer." },
            { status: 400 }
          );
        }
        updates.est_cost_php = parsed;
      }
    }

    if (body.tags !== undefined) updates.tags = parseTags(body.tags);
    if (body.image_url !== undefined)
      updates.image_url = parseOptionalText(body.image_url);
    if (body.maps_url !== undefined)
      updates.maps_url = parseOptionalText(body.maps_url);
    if (body.source_url !== undefined)
      updates.source_url = parseOptionalText(body.source_url);
    if (body.notes !== undefined) updates.notes = parseOptionalText(body.notes);
    if (body.address !== undefined)
      updates.address = parseOptionalText(body.address);

    if (body.lat !== undefined) updates.lat = body.lat;
    if (body.lng !== undefined) updates.lng = body.lng;

    if (Object.keys(updates).length === 0) {
      return NextResponse.json(
        { error: "No fields provided to update." },
        { status: 400 }
      );
    }

    const supabase = getSupabaseAdmin();
    const { data: place, error } = await supabase
      .from("places")
      .update(updates)
      .eq("id", placeId)
      .eq("workspace_id", workspace.id)
      .select(
        "id, workspace_id, board_mode, name, address, lat, lng, maps_url, source_url, image_url, budget_tier, est_cost_php, tags, notes, added_by, created_at"
      )
      .maybeSingle();

    if (error) throw error;
    if (!place) {
      return NextResponse.json({ error: "Place not found." }, { status: 404 });
    }

    await broadcastWorkspaceUpdated(shareCode, "place-updated");
    return NextResponse.json({ place });
  } catch (err) {
    console.error("PATCH /api/workspaces/[share_code]/places/[id] failed:", err);
    return NextResponse.json(
      { error: "Failed to update place." },
      { status: 500 }
    );
  }
}
