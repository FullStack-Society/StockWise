import AppShell from "@/components/layout/chrome/AppShell";
import { requireSession } from "@/lib/auth/session";
import { getAccountSettings } from "@/lib/api/settings";
import { listOrganizations } from "@/lib/api/organizations";

export const instant = false;

export default async function AppLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const session = await requireSession();
  const [settings, organizations] = await Promise.all([
    getAccountSettings(),
    listOrganizations(session.email),
  ]);
  const activeOrganization = organizations.find(
    (organization) => organization.organization_id === session.organizationId,
  );
  return (
    <AppShell settings={settings} organizationId={activeOrganization?.organization_id ?? null}>
      {children}
    </AppShell>
  );
}
