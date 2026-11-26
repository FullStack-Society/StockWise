class Organization {
  const Organization({
    required this.id,
    required this.name,
    required this.role,
  });
  final int id;
  final String name;
  final String role;

  factory Organization.fromJson(Map<String, dynamic> json) => Organization(
    id: int.parse(json['organization_id'].toString()),
    name: json['organization_name']?.toString() ?? 'Organization',
    role: json['role']?.toString() ?? 'staff',
  );
}
