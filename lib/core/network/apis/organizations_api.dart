import '../api_client.dart';
import '../api_response.dart';

class OrganizationsApi {
  OrganizationsApi(this.client);
  final ApiClient client;

  Future<List<Map<String, dynamic>>> members(
    String token,
    String email,
    int orgId,
  ) async => rowsFromApi(
    await client.get(
      '/api/organizations/$orgId/members',
      token: token,
      organizationId: orgId,
      query: {'actor_email': email},
    ),
  );

  Future<void> invite(
    String token,
    String email,
    int orgId,
    String inviteEmail,
    String role,
  ) async {
    await client.post(
      '/api/organizations/$orgId/invitations',
      token: token,
      organizationId: orgId,
      body: {
        'actor_email': email,
        'email': inviteEmail.trim().toLowerCase(),
        'role': role,
      },
    );
  }

  Future<void> removeMember(
    String token,
    String actorEmail,
    int orgId,
    String memberEmail,
  ) async {
    await client.delete(
      '/api/organizations/$orgId/members/${Uri.encodeComponent(memberEmail)}',
      token: token,
      organizationId: orgId,
      query: {'actor_email': actorEmail},
    );
  }

  Future<void> changeMemberRole(
    String token,
    String actorEmail,
    int orgId,
    String memberEmail,
    String role,
  ) async {
    await client.put(
      '/api/organizations/$orgId/members/${Uri.encodeComponent(memberEmail)}/role',
      token: token,
      organizationId: orgId,
      body: {'actor_email': actorEmail, 'role': role},
    );
  }

  Future<void> leaveOrganization(String token, int orgId, String email) async {
    await client.post(
      '/api/organizations/$orgId/leave',
      token: token,
      organizationId: orgId,
      query: {'email': email},
    );
  }

  Future<Map<String, dynamic>> updateOrganization(
    String token,
    int orgId,
    String email,
    String name,
  ) async => mapFromApi(
    await client.put(
      '/api/organizations/$orgId',
      token: token,
      organizationId: orgId,
      body: {'actor_email': email, 'organization_name': name.trim()},
    ),
  );

  Future<void> transferOwnership(
    String token,
    int orgId,
    String actorEmail,
    String targetEmail,
  ) async {
    await client.post(
      '/api/organizations/$orgId/transfer-ownership',
      token: token,
      organizationId: orgId,
      body: {
        'actor_email': actorEmail,
        'target_email': targetEmail.trim().toLowerCase(),
      },
    );
  }

  Future<void> deleteOrganization(String token, int orgId, String email) async {
    await client.delete(
      '/api/organizations/$orgId',
      token: token,
      organizationId: orgId,
      query: {'actor_email': email},
    );
  }

  Future<List<Map<String, dynamic>>> invitations(
    String token,
    String email,
  ) async => rowsFromApi(
    await client.get(
      '/api/organizations/invitations',
      token: token,
      query: {'email': email},
    ),
  );

  Future<List<Map<String, dynamic>>> leaveNotifications(
    String token,
    String email,
  ) async => rowsFromApi(
    await client.get(
      '/api/organizations/notifications',
      token: token,
      query: {'email': email},
    ),
  );

  Future<void> markLeaveNotificationRead(
    String token,
    String email,
    int notificationId,
  ) async {
    await client.put(
      '/api/organizations/notifications/$notificationId/read',
      token: token,
      query: {'email': email},
    );
  }

  Future<void> deleteLeaveNotification(
    String token,
    String email,
    int notificationId,
  ) async {
    await client.delete(
      '/api/organizations/notifications/$notificationId',
      token: token,
      query: {'email': email},
    );
  }

  Future<List<Map<String, dynamic>>> loginNotifications(
    String token,
    int orgId,
  ) async => rowsFromApi(
    await client.get(
      '/api/organizations/login-notifications',
      token: token,
      organizationId: orgId,
    ),
  );

  Future<void> markLoginNotificationRead(
    String token,
    int orgId,
    int notificationId,
  ) async {
    await client.put(
      '/api/organizations/login-notifications/$notificationId/read',
      token: token,
      organizationId: orgId,
    );
  }

  Future<void> heartbeat(String token, int orgId) async {
    await client.post(
      '/api/organizations/presence/heartbeat',
      token: token,
      organizationId: orgId,
    );
  }

  Future<void> publishMemberLogin(String token, int orgId) async {
    await client.post(
      '/api/organizations/member-login',
      token: token,
      organizationId: orgId,
    );
  }

  Future<Map<String, dynamic>> respondToInvitation(
    String token,
    int invitationId,
    String email,
    bool accept,
  ) async => mapFromApi(
    await client.post(
      '/api/organizations/invitations/$invitationId/respond',
      token: token,
      body: {'email': email, 'accept': accept},
    ),
  );
}
