class Ebook {
  final String id;
  final String title;
  final String author;
  final String? fileType;
  final int? fileSize;
  final String uploadDate;
  final String fileUrl;
  final String coverImageUrl;

  Ebook({
    required this.id,
    required this.title,
    required this.author,
    this.fileType,
    this.fileSize,
    required this.uploadDate,
    required this.fileUrl,
    required this.coverImageUrl,
  });

  factory Ebook.fromJson(Map<String, dynamic> json) {
    return Ebook(
      id: json['id'] ?? '',
      title: json['title'] ?? 'Unknown Title',
      author: json['author'] ?? 'Unknown Author',
      fileType: json['file_type'],
      fileSize: json['file_size'],
      uploadDate: json['upload_date'] ?? DateTime.now().toString(),
      fileUrl: json['file_url'] ?? '',
      coverImageUrl: json['cover_image_url'] ?? '',
    );
  }
}
