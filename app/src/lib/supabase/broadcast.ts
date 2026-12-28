import "server-only";
import { getSupabaseAdmin } from "./admin";

export async function broadcastWorkspaceUpdated(
  shareCode: string,
  reason?: string
): Promise<void> {
  try {
    const supabase = getSupabaseAdmin();
    const channel = supabase.channel(`workspace:${shareCode}`);
    try {
      await channel.httpSend("workspace-updated", {
        reason: reason ?? "mutation",
        at: Date.now(),
      });
    } finally {
      void supabase.removeChannel(channel);
    }
  } catch (err) {
    console.warn("Realtime broadcast failed (non-fatal):", err);
  }
}
