import 'package:cloud_firestore/cloud_firestore.dart';

const pinboardExtent = 2400.0;

class PinboardItem {
  const PinboardItem({
    required this.id,
    required this.coupleId,
    required this.ownerId,
    required this.imageRef,
    required this.x,
    required this.y,
    this.scale = 1.0,
    this.rotation = 0.0,
    required this.updatedBy,
    required this.updatedAt,
    this.revision = 1,
    this.isSticker = false,
    this.thumbnailRef,
    this.dominantColor,
  });

  final String id;
  final String coupleId;
  final String ownerId;
  final String imageRef;
  final double x;
  final double y;
  final double scale;
  final double rotation;
  final String updatedBy;
  final DateTime updatedAt;
  final int revision;
  final bool isSticker;
  final String? thumbnailRef;
  final int? dominantColor;

  PinboardItem copyWith({
    double? x,
    double? y,
    double? scale,
    double? rotation,
    String? updatedBy,
    DateTime? updatedAt,
    int? revision,
  }) => PinboardItem(
    id: id,
    coupleId: coupleId,
    ownerId: ownerId,
    imageRef: imageRef,
    isSticker: isSticker,
    thumbnailRef: thumbnailRef,
    dominantColor: dominantColor,
    x: x ?? this.x,
    y: y ?? this.y,
    scale: scale ?? this.scale,
    rotation: rotation ?? this.rotation,
    updatedBy: updatedBy ?? this.updatedBy,
    updatedAt: updatedAt ?? this.updatedAt,
    revision: revision ?? this.revision,
  );

  Map<String, dynamic> toFirestore({bool useServerTimestamp = false}) => {
    'coupleId': coupleId,
    'ownerId': ownerId,
    'imageRef': imageRef,
    'isSticker': isSticker,
    'thumbnailRef': thumbnailRef,
    'dominantColor': dominantColor,
    'normalizedX': x / pinboardExtent,
    'normalizedY': y / pinboardExtent,
    'x': x,
    'y': y,
    'scale': scale,
    'rotation': rotation,
    'updatedBy': updatedBy,
    'updatedAt': useServerTimestamp
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(updatedAt.toUtc()),
    'revision': revision,
  };

  factory PinboardItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    String? coupleId,
  }) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawUpdated = data['updatedAt'];
    final updatedAt = rawUpdated is Timestamp
        ? rawUpdated.toDate()
        : DateTime.now().toUtc();
    return PinboardItem(
      id: doc.id,
      coupleId: data['coupleId'] as String? ?? coupleId ?? '',
      ownerId: data['ownerId'] as String? ?? '',
      imageRef: data['imageRef'] as String? ?? '',
      isSticker: data['isSticker'] as bool? ?? false,
      thumbnailRef: data['thumbnailRef'] as String?,
      dominantColor: (data['dominantColor'] as num?)?.toInt(),
      x: (data['x'] as num?)?.toDouble() ?? 1000.0,
      y: (data['y'] as num?)?.toDouble() ?? 1000.0,
      scale: (data['scale'] as num?)?.toDouble() ?? 1.0,
      rotation: (data['rotation'] as num?)?.toDouble() ?? 0.0,
      updatedBy: data['updatedBy'] as String? ?? '',
      updatedAt: updatedAt,
      revision: (data['revision'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'coupleId': coupleId,
    'ownerId': ownerId,
    'imageRef': imageRef,
    'isSticker': isSticker,
    'thumbnailRef': thumbnailRef,
    'dominantColor': dominantColor,
    'x': x,
    'y': y,
    'scale': scale,
    'rotation': rotation,
    'updatedBy': updatedBy,
    'updatedAt': updatedAt.toIso8601String(),
    'revision': revision,
  };

  factory PinboardItem.fromJson(Map<String, dynamic> json) => PinboardItem(
    id: json['id'] as String,
    coupleId: json['coupleId'] as String? ?? '',
    ownerId: json['ownerId'] as String? ?? '',
    imageRef: json['imageRef'] as String? ?? '',
    isSticker: json['isSticker'] as bool? ?? false,
    thumbnailRef: json['thumbnailRef'] as String?,
    dominantColor: (json['dominantColor'] as num?)?.toInt(),
    x: (json['x'] as num?)?.toDouble() ?? 1000.0,
    y: (json['y'] as num?)?.toDouble() ?? 1000.0,
    scale: (json['scale'] as num?)?.toDouble() ?? 1.0,
    rotation: (json['rotation'] as num?)?.toDouble() ?? 0.0,
    updatedBy: json['updatedBy'] as String? ?? '',
    updatedAt:
        DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
        DateTime.now().toUtc(),
    revision: (json['revision'] as num?)?.toInt() ?? 1,
  );
}
