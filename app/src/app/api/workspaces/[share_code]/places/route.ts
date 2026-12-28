import { parseVisitDetails, VISIT_COLUMNS } from "@/lib/visit-fields";
import { validatePlaceFields } from "@/lib/place-fields";
import { NextResponse } from "next/server";
import { getSupabaseAdmin } from "@/lib/supabase/admin";
import { broadcastWorkspaceUpdated } from "@/lib/supabase/broadcast";
import { isUuid, isValidShareCode } from "@/lib/share-code";
import {
  assertMemberInWorkspace,
  getWorkspaceByShareCode,
} from "@/lib/workspace-data";
import type { BoardMode, BudgetTier } from "@/lib/types";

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

    const body = (await request.json().catch(() => null)) as Record<string, unknown> | null;
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return NextResponse.json({ error: "Expected a JSON object." }, { status: 400 });
    }
    const fieldError = validatePlaceFields(body);
    if (fieldError) return NextResponse.json({ error: fieldError }, { status: 400 });

    const { mark_visited: markVisited, rating } = body;
    if (markVisited !== undefined && typeof markVisited !== "boolean") {
      return NextResponse.json({ error: "mark_visited must be a boolean." }, { status: 400 });
    }
    if (rating != null && (typeof rating !== "number" || !Number.isInteger(rating) || rating < 1 || rating > 5)) {
      return NextResponse.json({ error: "rating must be null or an integer from 1 to 5." }, { status: 400 });
    }

    const details = parseVisitDetails(body);
    if (typeof details === "string") return NextResponse.json({ error: details }, { status: 400 });

    const addedBy = typeof body.added_by === "string" ? body.added_by : "";
    if (!isUuid(addedBy)) {
      return NextResponse.json(
        { error: "Valid member ID (added_by) is required." },
        { status: 400 }
      );
    }

    const isMember = await assertMemberInWorkspace(workspace.id, addedBy);
    if (!isMember) {
      return NextResponse.json(
        { error: "Member does not belong to this workspace." },
        { status: 403 }
      );
    }

    const boardMode = body.board_mode;
    if (boardMode !== "eat" && boardMode !== "trip") {
      return NextResponse.json(
        { error: "board_mode must be 'eat' or 'trip'." },
        { status: 400 }
      );
    }

    const name = typeof body.name === "string" ? body.name.trim() : "";
    if (name.length < 1 || name.length > 120) {
      return NextResponse.json(
        { error: "Place name must be between 1 and 120 characters." },
        { status: 400 }
      );
    }

    const budgetTier = Number(body.budget_tier);
    if (!Number.isInteger(budgetTier) || budgetTier < 1 || budgetTier > 4) {
      return NextResponse.json(
        { error: "budget_tier must be an integer between 1 and 4." },
        { status: 400 }
      );
    }

    let estCostPhp: number | null = null;
    if (
      body.est_cost_php !== null &&
      body.est_cost_php !== undefined &&
      body.est_cost_php !== ""
    ) {
      const parsed = Number(body.est_cost_php);
      if (!Number.isInteger(parsed) || parsed < 0) {
        return NextResponse.json(
          { error: "est_cost_php must be a non-negative integer." },
          { status: 400 }
        );
      }
      estCostPhp = parsed;
    }

    const supabase = getSupabaseAdmin();
    const { data: place, error } = await supabase
      .from("places")
      .insert({
        workspace_id: workspace.id,
        board_mode: boardMode as BoardMode,
        name,
        budget_tier: budgetTier as BudgetTier,
        est_cost_php: estCostPhp,
        tags: parseTags(body.tags),
        image_url: parseOptionalText(body.image_url),
        maps_url: parseOptionalText(body.maps_url),
        source_url: parseOptionalText(body.source_url),
        notes: parseOptionalText(body.notes),
        address: parseOptionalText(body.address),
        lat: body.lat ?? null,
        lng: body.lng ?? null,
        added_by: addedBy,
      })
      .select(
        "id, workspace_id, board_mode, name, address, lat, lng, maps_url, source_url, image_url, budget_tier, est_cost_php, tags, notes, added_by, created_at"
      )
      .single();

    if (error) throw error;

    if (!markVisited) {
      await broadcastWorkspaceUpdated(shareCode, "place-created");
      return NextResponse.json({ place, visit: null }, { status: 201 });
    }

    const { data: visit, error: visitError } = await supabase.from("place_visits")
      .upsert({ place_id: place.id, member_id: addedBy, rating: rating ?? null, ...details })
      .select(VISIT_COLUMNS).single();
    if (visitError) {
      console.error("Place saved but visit failed:", visitError);
      return NextResponse.json({
        place,
        visit: null,
        warning: "Place saved, but the visit could not be logged. Mark it visited from its card.",
      }, { status: 201 });
    }
    await broadcastWorkspaceUpdated(shareCode, "place-created");
    return NextResponse.json({ place, visit }, { status: 201 });
  } catch (err) {
    console.error("POST /api/workspaces/[share_code]/places failed:", err);
    return NextResponse.json(
      { error: "Failed to save place." },
      { status: 500 }
    );
  }
}
