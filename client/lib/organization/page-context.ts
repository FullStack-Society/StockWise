import "server-only";

import { redirect } from "next/navigation";
import { requireSession } from "@/lib/auth/session";
import { listOrganizations } from "@/lib/api/organizations";

export async function getOrganizationPageContext() {
  const session = await requireSession();
  const organizations = await listOrganizations(session.email);
  const organization =
    organizations.find(
      (item) => item.organization_id === session.organizationId,
    ) ?? null;

  if (!organization) redirect("/pages/settings");

  return {
    session: { ...session, role: organization.role },
    organization,
  };
}
