import { NextResponse } from "next/server";
import { isValidShareCode } from "@/lib/share-code";
import { getWorkspacePayload } from "@/lib/workspace-data";

export async function GET(
  _request: Request,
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

    const payload = await getWorkspacePayload(shareCode);
    if (!payload) {
      return NextResponse.json(
        { error: "Workspace not found." },
        { status: 404 }
      );
    }

    return NextResponse.json(payload);
  } catch (err) {
    console.error("GET /api/workspaces/[share_code] failed:", err);
    return NextResponse.json(
      { error: "Failed to load workspace." },
      { status: 500 }
    );
  }
}
