import { notFound } from "next/navigation";
import WorkspaceShell from "@/components/WorkspaceShell";
import { isValidShareCode } from "@/lib/share-code";
import { getWorkspacePayload } from "@/lib/workspace-data";

export const dynamic = "force-dynamic";

export default async function WorkspacePage(context: {
  params: Promise<{ share_code: string }>;
}) {
  const { share_code: shareCode } = await context.params;
  if (!isValidShareCode(shareCode)) {
    notFound();
  }

  const payload = await getWorkspacePayload(shareCode);
  if (!payload) {
    notFound();
  }

  return <WorkspaceShell initialData={payload} />;
}
