import 'dart:typed_data';

/// The logged-in employee. Later this will be built from the
/// Frappe "Employee" DocType response.
class Employee {
  final String id; // e.g. EE-00237 (Frappe Employee name)
  final String name;
  final String designation;
  final DateTime? lastPunch; // last check-in/out time, null if none
  final String company;
  final String department;
  final String reportingManager;
  final String workLocation;
  final String? email;
  final String? phone;
  final String? emergencyContact;

  /// Profile photo bytes (JPEG/PNG). null -> show the name's first letter.
  /// Later (Frappe): upload the file and keep the Employee "image" URL instead.
  final Uint8List? photo;

  const Employee({
    required this.id,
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
    this.photo,
  });

  /// Same employee with a new photo. Pass null to remove the photo.
  Employee withPhoto(Uint8List? photo) => Employee(
        id: id,
        name: name,
        designation: designation,
        lastPunch: lastPunch,
        company: company,
        department: department,
        reportingManager: reportingManager,
        workLocation: workLocation,
        email: email,
        phone: phone,
        emergencyContact: emergencyContact,
        photo: photo,
      );

  /// First letter of the name for the avatar circle.
  String get initial => name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
}
