import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum EventType { kumpul, rapat, kerjaBakti, lainnya }
enum AttendanceMode { offline, online, hybrid }
enum AttendanceStatus { hadir, izin, tidakHadir, belum }
enum AttendanceType { rsvp, presence }

class EventModel extends Equatable {
  final String id;
  final String tenantId;
  final String title;
  final String? description;
  final EventType eventType;
  final AttendanceMode attendanceMode;
  final String? location;
  final String? onlineLink;
  final DateTime eventDate;
  final String createdBy;
  final String creatorName;
  final DateTime createdAt;
  final bool isActive;
  final List<String>? invitedMemberIds; // null or empty means public

  const EventModel({
    required this.id,
    required this.tenantId,
    required this.title,
    this.description,
    required this.eventType,
    required this.attendanceMode,
    this.location,
    this.onlineLink,
    required this.eventDate,
    required this.createdBy,
    required this.creatorName,
    required this.createdAt,
    this.isActive = true,
    this.invitedMemberIds,
  });

  factory EventModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return EventModel(
      id: doc.id,
      tenantId: data['tenantId'] ?? '',
      title: data['title'] ?? '',
      description: data['description'],
      eventType: EventType.values.firstWhere(
        (e) => e.name == data['eventType'],
        orElse: () => EventType.lainnya,
      ),
      attendanceMode: AttendanceMode.values.firstWhere(
        (e) => e.name == data['attendanceMode'],
        orElse: () => AttendanceMode.offline,
      ),
      location: data['location'],
      onlineLink: data['onlineLink'],
      eventDate: (data['eventDate'] as Timestamp).toDate(),
      createdBy: data['createdBy'] ?? '',
      creatorName: data['creatorName'] ?? '',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      isActive: data['isActive'] ?? true,
      invitedMemberIds: data['invitedMemberIds'] != null 
          ? List<String>.from(data['invitedMemberIds']) 
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tenantId': tenantId,
      'title': title,
      'description': description,
      'eventType': eventType.name,
      'attendanceMode': attendanceMode.name,
      'location': location,
      'onlineLink': onlineLink,
      'eventDate': Timestamp.fromDate(eventDate),
      'createdBy': createdBy,
      'creatorName': creatorName,
      'createdAt': Timestamp.fromDate(createdAt),
      'isActive': isActive,
      'invitedMemberIds': invitedMemberIds,
    };
  }

  String get eventTypeLabel {
    switch (eventType) {
      case EventType.kumpul:
        return 'Kumpul';
      case EventType.rapat:
        return 'Rapat';
      case EventType.kerjaBakti:
        return 'Kerja Bakti';
      case EventType.lainnya:
        return 'Lainnya';
    }
  }

  String get attendanceModeLabel {
    switch (attendanceMode) {
      case AttendanceMode.offline:
        return 'Langsung';
      case AttendanceMode.online:
        return 'Online';
      case AttendanceMode.hybrid:
        return 'Hybrid';
    }
  }

  bool get isPast => DateTime.now().isAfter(eventDate);
  bool get isToday {
    final now = DateTime.now();
    return eventDate.year == now.year &&
        eventDate.month == now.month &&
        eventDate.day == now.day;
  }

  bool get canRSVP {
    final now = DateTime.now();
    // RSVP until H-1 (end of day)
    final deadline = DateTime(eventDate.year, eventDate.month, eventDate.day).subtract(const Duration(seconds: 1));
    return now.isBefore(deadline);
  }

  bool get canConfirmPresence {
    return isToday;
  }

  bool get isPublic => invitedMemberIds == null || invitedMemberIds!.isEmpty;

  bool isUserInvited(String? memberId) {
    if (isPublic) return true;
    if (memberId == null) return false;
    return invitedMemberIds!.contains(memberId);
  }

  @override
  List<Object?> get props => [
        id, tenantId, title, description, eventType,
        attendanceMode, location, onlineLink, eventDate,
        createdBy, creatorName, createdAt, isActive,
        invitedMemberIds,
      ];
}

class AttendanceRecord extends Equatable {
  final String id;
  final String eventId;
  final String memberId;
  final String memberName;
  final AttendanceStatus status;
  final AttendanceType type;
  final bool isOnline;
  final String? note;
  final DateTime? checkedInAt;

  const AttendanceRecord({
    required this.id,
    required this.eventId,
    required this.memberId,
    required this.memberName,
    this.status = AttendanceStatus.belum,
    this.type = AttendanceType.presence,
    this.isOnline = false,
    this.note,
    this.checkedInAt,
  });

  factory AttendanceRecord.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AttendanceRecord(
      id: doc.id,
      eventId: data['eventId'] ?? '',
      memberId: data['memberId'] ?? '',
      memberName: data['memberName'] ?? '',
      status: AttendanceStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => AttendanceStatus.belum,
      ),
      type: AttendanceType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => AttendanceType.presence,
      ),
      isOnline: data['isOnline'] ?? false,
      note: data['note'],
      checkedInAt: data['checkedInAt'] != null
          ? (data['checkedInAt'] as Timestamp).toDate()
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'eventId': eventId,
      'memberId': memberId,
      'memberName': memberName,
      'status': status.name,
      'type': type.name,
      'isOnline': isOnline,
      'note': note,
      'checkedInAt': checkedInAt != null ? Timestamp.fromDate(checkedInAt!) : null,
    };
  }

  String get statusLabel {
    switch (status) {
      case AttendanceStatus.hadir:
        return isOnline ? 'Hadir (Online)' : 'Hadir';
      case AttendanceStatus.izin:
        return 'Izin';
      case AttendanceStatus.tidakHadir:
        return 'Tidak Hadir';
      case AttendanceStatus.belum:
        return 'Belum Absen';
    }
  }

  bool get isRSVP => type == AttendanceType.rsvp;
  bool get isPresence => type == AttendanceType.presence;

  @override
  List<Object?> get props => [
        id, eventId, memberId, memberName, status, type, isOnline, note, checkedInAt,
      ];
}
