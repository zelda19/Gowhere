import { VISIT_COLUMNS } from "./visit-fields";
import "server-only";
import { getSupabaseAdmin } from "@/lib/supabase/admin";
import type {
  Member,
  Outing,
  Place,
  PlaceVisit,
  Rsvp,
  Vote,
  Workspace,
  WorkspacePayload,
} from "@/lib/types";

export async function getWorkspaceByShareCode(
  shareCode: string
): Promise<Workspace | null> {
  const supabase = getSupabaseAdmin();
  const { data, error } = await supabase
    .from("workspaces")
    .select("id, name, share_code, created_at")
    .eq("share_code", shareCode)
    .maybeSingle();

  if (error) {
    throw error;
  }
  return (data as Workspace | null) ?? null;
}

export async function getWorkspacePayload(
  shareCode: string
): Promise<WorkspacePayload | null> {
  const workspace = await getWorkspaceByShareCode(shareCode);
  if (!workspace) return null;

  const supabase = getSupabaseAdmin();
  const [membersRes, placesRes, visitsRes, outingsRes, rsvpsRes, votesRes] =
    await Promise.all([
      supabase
        .from("members")
        .select("id, workspace_id, display_name, avatar_color, created_at")
        .eq("workspace_id", workspace.id)
        .order("created_at", { ascending: true }),
      supabase
        .from("places")
        .select(
          "id, workspace_id, board_mode, name, address, lat, lng, maps_url, source_url, image_url, budget_tier, est_cost_php, tags, notes, added_by, created_at"
        )
        .eq("workspace_id", workspace.id)
        .order("created_at", { ascending: false }),
      supabase
        .from("place_visits")
        .select(
          `${VISIT_COLUMNS}, places!inner(), members!inner()`
        )
        .eq("places.workspace_id", workspace.id)
        .eq("members.workspace_id", workspace.id),
      supabase
        .from("outings")
        .select(
          "id, workspace_id, board_mode, title, status, anchor_label, anchor_lat, anchor_lng, max_votes_per_member, winner_place_id, planned_date, created_at"
        )
        .eq("workspace_id", workspace.id)
        .order("created_at", { ascending: false }),
      supabase
        .from("rsvps")
        .select(
          "outing_id, member_id, status, max_budget_tier, dietary_note, outings!inner(), members!inner()"
        )
        .eq("outings.workspace_id", workspace.id)
        .eq("members.workspace_id", workspace.id),
      supabase
        .from("votes")
        .select(
          "outing_id, place_id, member_id, vote_type, created_at, outings!inner(), places!inner(), members!inner()"
        )
        .eq("outings.workspace_id", workspace.id)
        .eq("places.workspace_id", workspace.id)
        .eq("members.workspace_id", workspace.id),
    ]);

  if (membersRes.error) throw membersRes.error;
  if (placesRes.error) throw placesRes.error;
  if (visitsRes.error) throw visitsRes.error;
  if (outingsRes.error) throw outingsRes.error;
  if (rsvpsRes.error) throw rsvpsRes.error;
  if (votesRes.error) throw votesRes.error;

  return {
    workspace,
    members: (membersRes.data ?? []) as Member[],
    places: (placesRes.data ?? []) as Place[],
    place_visits: (visitsRes.data ?? []) as PlaceVisit[],
    outings: (outingsRes.data ?? []) as Outing[],
    rsvps: (rsvpsRes.data ?? []) as Rsvp[],
    votes: (votesRes.data ?? []) as Vote[],
  };
}

export async function assertMemberInWorkspace(
  workspaceId: string,
  memberId: string
): Promise<boolean> {
  const supabase = getSupabaseAdmin();
  const { data, error } = await supabase
    .from("members")
    .select("id")
    .eq("id", memberId)
    .eq("workspace_id", workspaceId)
    .maybeSingle();

  if (error) throw error;
  return Boolean(data);
}
