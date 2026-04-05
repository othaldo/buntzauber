class ImportedColoringPageRecord {
  const ImportedColoringPageRecord({
    required this.id,
    required this.title,
    required this.normalizedImageBase64,
    required this.createdAtIso8601,
  });

  final String id;
  final String title;
  final String normalizedImageBase64;
  final String createdAtIso8601;

  factory ImportedColoringPageRecord.fromJson(Map<String, dynamic> json) {
    return ImportedColoringPageRecord(
      id: json['id'] as String,
      title: json['title'] as String,
      normalizedImageBase64: json['normalizedImageBase64'] as String,
      createdAtIso8601: json['createdAtIso8601'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'normalizedImageBase64': normalizedImageBase64,
      'createdAtIso8601': createdAtIso8601,
    };
  }
}
