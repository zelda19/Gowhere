export type BoardMode = "eat" | "trip";
export type BudgetTier = 1 | 2 | 3 | 4;
export type OutingStatus = "open" | "locked" | "done";
export type RsvpStatus = "going" | "maybe" | "out";
export type VoteType = "up" | "veto";

export interface Workspace {
  id: string;
  name: string;
  share_code: string;
  created_at: string;
}

export interface Member {
  id: string;
  workspace_id: string;
  display_name: string;
  avatar_color: string | null;
  created_at: string;
}

export interface Place {
  id: string;
  workspace_id: string;
  board_mode: BoardMode;
  name: string;
  address: string | null;
  lat: number | null;
  lng: number | null;
  maps_url: string | null;
  source_url: string | null;
  image_url: string | null;
  budget_tier: BudgetTier;
  est_cost_php: number | null;
  tags: string[];
  notes: string | null;
  added_by: string | null;
  created_at: string;
}

export interface Pin {
  lat: number;
  lng: number;
  address?: string;
}

export type DishVerdict = "loved" | "liked" | "skip";
export type VisitDish = { name: string; verdict: DishVerdict };
export interface VisitDetails {
  review_note: string | null;
  dishes: VisitDish[];
  photo_url: string | null;
}

export interface PlaceVisit extends VisitDetails {
  place_id: string;
  member_id: string;
  visited_at: string;
  rating: number | null;
}

export interface Outing {
  id: string;
  workspace_id: string;
  board_mode: BoardMode;
  title: string;
  status: OutingStatus;
  anchor_label: string | null;
  anchor_lat: number | null;
  anchor_lng: number | null;
  max_votes_per_member: number;
  winner_place_id: string | null;
  planned_date: string | null;
  created_at: string;
}

export interface Rsvp {
  outing_id: string;
  member_id: string;
  status: RsvpStatus;
  max_budget_tier: BudgetTier | null;
  dietary_note: string | null;
}

export interface Vote {
  outing_id: string;
  place_id: string;
  member_id: string;
  vote_type: VoteType;
  created_at: string;
}

export interface WorkspacePayload {
  workspace: Workspace;
  members: Member[];
  places: Place[];
  place_visits: PlaceVisit[];
  outings: Outing[];
  rsvps: Rsvp[];
  votes: Vote[];
}

export interface StoredMemberSession {
  workspaceId: string;
  memberId: string;
}

export interface RecentBoard {
  shareCode: string;
  name: string;
  memberName: string;
  visitedAt: string;
}
