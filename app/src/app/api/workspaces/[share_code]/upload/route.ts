import { randomUUID } from "node:crypto";
import { NextResponse } from "next/server";
import { isUuid, isValidShareCode } from "@/lib/share-code";
import { getSupabaseAdmin } from "@/lib/supabase/admin";
import { assertMemberInWorkspace, getWorkspaceByShareCode } from "@/lib/workspace-data";

const limit = 2 * 1024 * 1024;
const bucket = "place-photos";
const extensions = new Map([["image/jpeg", "jpg"], ["image/png", "png"], ["image/webp", "webp"]]);

export async function POST(request: Request, context: { params: Promise<{ share_code: string }> }) {
  const { share_code: code } = await context.params;
  if (!isValidShareCode(code)) return NextResponse.json({ error: "Invalid workspace code." }, { status: 400 });
  if (Number(request.headers.get("content-length")) > limit + 16384) {
    return NextResponse.json({ error: "Photo must be at most 2 MB." }, { status: 413 });
  }
  const data = await request.formData().catch(() => null);
  const member = data?.get("member_id");
  const file = data?.get("file");
  if (typeof member !== "string" || !isUuid(member) || !(file instanceof File) || !file.size) {
    return NextResponse.json({ error: "A member and photo are required." }, { status: 400 });
  }
  if (file.size > limit) return NextResponse.json({ error: "Photo must be at most 2 MB." }, { status: 413 });
  const ext = extensions.get(file.type);
  const header = Buffer.from(await file.slice(0, 12).arrayBuffer());
  const matches = ext === "jpg" ? header.subarray(0, 3).equals(Buffer.from([255, 216, 255]))
    : ext === "png" ? header.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))
    : ext === "webp" && header.toString("ascii", 0, 4) === "RIFF" && header.toString("ascii", 8, 12) === "WEBP";
  if (!ext || !matches) return NextResponse.json({ error: "Choose a JPEG, PNG, or WebP photo." }, { status: 415 });

  try {
    const workspace = await getWorkspaceByShareCode(code);
    if (!workspace) return NextResponse.json({ error: "Workspace not found." }, { status: 404 });
    if (!(await assertMemberInWorkspace(workspace.id, member))) {
      return NextResponse.json({ error: "Member does not belong to this workspace." }, { status: 403 });
    }
    const storage = getSupabaseAdmin().storage;
    let found = await storage.getBucket(bucket);
    if (!found.data) {
      const created = await storage.createBucket(bucket, { public: true, fileSizeLimit: limit, allowedMimeTypes: [...extensions.keys()] });
      if (created.error) {
        found = await storage.getBucket(bucket);
        if (!found.data) throw created.error;
      }
    }
    if (found.data && !found.data.public) throw new Error("Photo bucket is not public.");
    const path = `${workspace.id}/${randomUUID()}.${ext}`;
    const photos = storage.from(bucket);
    const { error } = await photos.upload(path, file, { contentType: file.type });
    if (error) throw error;
    return NextResponse.json({ url: photos.getPublicUrl(path).data.publicUrl }, { status: 201 });
  } catch (error) {
    console.error("Photo upload failed:", error);
    return NextResponse.json({ error: "Could not upload photo." }, { status: 500 });
  }
}
