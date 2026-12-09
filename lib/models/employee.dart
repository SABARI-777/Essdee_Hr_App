import 'dart:typed_data';

class Employee {
  final String id;
  final String userId; // my User id, as stored in a request's approver field
  final String name;
  final String designation;
  final DateTime? lastPunch;
  final String company;
  final String department;
  final String reportingManager;
  final String workLocation;
  final String? email;
  final String? phone;
  final String? emergencyContact;
  final DateTime? dateOfJoining; // first month of the attendance calendar

  /// Someone's Reports To is me: shows the Team Requests tab.
  final bool hasTeam;

  /// null -> show the name's first letter.
  final Uint8List? photo;

  const Employee({
    required this.id,
    this.userId = '',
    required this.name,
    required this.designation,
    this.lastPunch,
    this.company = '',
    this.department = '',
    this.reportingManager = '',
    this.workLocation = '',
    this.email,
    this.phone,
    this.emergencyContact,
    this.dateOfJoining,
    this.hasTeam = false,
    this.photo,
  });

  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
}
