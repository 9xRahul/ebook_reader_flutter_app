import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:dio/dio.dart';

import '../models/ebook.dart';
import '../services/user_prefs_service.dart';
import 'pdf_reader_screen.dart';
import 'epub_reader_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../utils/snackbar_utils.dart';

class AboutDocumentScreen extends StatefulWidget {
  final Ebook ebook;
  final bool isLocal;
  final String? localPath;

  const AboutDocumentScreen({
    super.key,
    required this.ebook,
    required this.isLocal,
    this.localPath,
  });

  @override
  State<AboutDocumentScreen> createState() => _AboutDocumentScreenState();
}

class _AboutDocumentScreenState extends State<AboutDocumentScreen> {
  bool _isFavorite = false;
  ReadingStatus _status = ReadingStatus.unread;
  String? _bookmarkStr;
  late bool _isLocal;
  bool _isDownloading = false;

  @override
  void initState() {
    super.initState();
    _isLocal = widget.isLocal;
    _loadPrefs();
  }

  Future<void> _downloadEbook() async {
    setState(() {
      _isDownloading = true;
    });
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final cleanUrl = widget.ebook.fileUrl.split('?').first.toLowerCase();
      final ext = cleanUrl.endsWith('.epub') ? 'epub' : 'pdf';
      final savePath = '${docDir.path}/${widget.ebook.id}.$ext';

      await Dio().download(widget.ebook.fileUrl, savePath);
      
      setState(() {
        _isLocal = true;
        _isDownloading = false;
      });
      if (mounted) {
        SnackbarUtils.show(context, 'Download complete! Offline reading is now available.');
      }
    } catch (e) {
      setState(() {
        _isDownloading = false;
      });
      if (mounted) {
        SnackbarUtils.show(context, 'Failed to download: $e', isError: true);
      }
    }
  }

  Future<void> _loadPrefs() async {
    final fav = await UserPrefsService.isFavorite(widget.ebook.id);
    final status = await UserPrefsService.getReadingStatus(widget.ebook.id);
    final bookmark = await UserPrefsService.getBookmark(widget.ebook.id);
    if (mounted) {
      setState(() {
        _isFavorite = fav;
        _status = status;
        _bookmarkStr = bookmark;
      });
    }
  }

  void _toggleFavorite() async {
    await UserPrefsService.toggleFavorite(widget.ebook.id);
    _loadPrefs();
  }

  void _cycleStatus() async {
    ReadingStatus nextStatus;
    switch (_status) {
      case ReadingStatus.unread:
        nextStatus = ReadingStatus.reading;
        break;
      case ReadingStatus.reading:
        nextStatus = ReadingStatus.completed;
        break;
      case ReadingStatus.completed:
        nextStatus = ReadingStatus.unread;
        break;
    }
    await UserPrefsService.setReadingStatus(widget.ebook.id, nextStatus);
    _loadPrefs();
  }

  Future<void> _promptDelete() async {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF162B34),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Remove Download', style: TextStyle(color: Colors.white)),
          content: Text('Delete "${widget.ebook.title}" from your device?', style: const TextStyle(color: Colors.white70)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                final docDir = await getApplicationDocumentsDirectory();
                final cleanUrl = widget.ebook.fileUrl.split('?').first.toLowerCase();
                final ext = cleanUrl.endsWith('.epub') ? 'epub' : 'pdf';
                final file = File('${docDir.path}/${widget.ebook.id}.$ext');
                if (await file.exists()) {
                  await file.delete();
                }
                setState(() {
                  _isLocal = false;
                });
                if (mounted) {
                  SnackbarUtils.show(context, 'Download removed.');
                }
              },
              child: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        );
      },
    );
  }

  void _openReader() async {
    String cleanUrl = widget.ebook.fileUrl.split('?').first.toLowerCase();
    String? localPath = widget.localPath;
    if (_isLocal && localPath == null) {
      final docDir = await getApplicationDocumentsDirectory();
      final ext = cleanUrl.endsWith('.epub') ? 'epub' : 'pdf';
      localPath = '${docDir.path}/${widget.ebook.id}.$ext';
    }

    if (!mounted) return;

    if (cleanUrl.endsWith('.epub')) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EpubReaderScreen(
            ebookId: widget.ebook.id,
            title: widget.ebook.title,
            urlOrPath: _isLocal ? localPath! : widget.ebook.fileUrl,
            isLocal: _isLocal,
          ),
        ),
      ).then((_) => _loadPrefs());
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfReaderScreen(
            ebookId: widget.ebook.id,
            title: widget.ebook.title,
            urlOrPath: _isLocal ? localPath! : widget.ebook.fileUrl.split('?').first,
            isLocal: _isLocal,
          ),
        ),
      ).then((_) => _loadPrefs());
    }
  }

  Widget _buildCoverImage() {
    if (widget.ebook.coverImageUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: widget.ebook.coverImageUrl,
        fit: BoxFit.contain,
        placeholder: (context, url) => const Center(child: CircularProgressIndicator(color: Colors.cyan)),
        errorWidget: (context, url, error) => const Icon(Icons.book, size: 100, color: Colors.grey),
      );
    }
    final cleanUrl = widget.ebook.fileUrl.split('?').first.toLowerCase();
    if (cleanUrl.endsWith('.pdf')) {
      return CachedNetworkImage(
        imageUrl: cleanUrl.replaceAll('.pdf', '.jpg'),
        fit: BoxFit.contain,
        placeholder: (context, url) => const Center(child: CircularProgressIndicator(color: Colors.cyan)),
        errorWidget: (context, url, error) => const Icon(Icons.picture_as_pdf, size: 100, color: Colors.grey),
      );
    }
    return const Icon(Icons.book, size: 100, color: Colors.grey);
  }

  IconData _getStatusIcon() {
    switch (_status) {
      case ReadingStatus.unread:
        return Icons.watch_later_outlined;
      case ReadingStatus.reading:
        return Icons.menu_book;
      case ReadingStatus.completed:
        return Icons.done_all;
    }
  }

  String _getStatusText() {
    switch (_status) {
      case ReadingStatus.unread:
        return 'Unread';
      case ReadingStatus.reading:
        return 'Reading Now';
      case ReadingStatus.completed:
        return 'Have Read';
    }
  }

  String _formatDate(String isoString) {
    try {
      final date = DateTime.parse(isoString);
      return DateFormat('MMM d, yyyy • h:mm a').format(date);
    } catch (e) {
      return isoString;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('About Document'),
        actions: [
          TextButton(
            onPressed: _openReader,
            child: const Text(
              'READ',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cover Image Section
            Container(
              width: double.infinity,
              height: 300,
              padding: const EdgeInsets.all(20),
              color: Colors.black12,
              child: Hero(
                tag: 'book_cover_${widget.ebook.id}',
                child: _buildCoverImage(),
              ),
            ),
            
            // Title & Author
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.ebook.title,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.ebook.author,
                    style: const TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Uploaded: ${_formatDate(widget.ebook.uploadDate)}',
                    style: const TextStyle(fontSize: 12, color: Colors.white54),
                  ),
                ],
              ),
            ),
            
            // Action Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    icon: Icon(
                      _isFavorite ? Icons.star : Icons.star_border,
                      color: _isFavorite ? Colors.amber : Colors.white,
                      size: 32,
                    ),
                    onPressed: _toggleFavorite,
                  ),
                  IconButton(
                    icon: Icon(_getStatusIcon(), size: 32),
                    tooltip: _getStatusText(),
                    onPressed: _cycleStatus,
                  ),
                  IconButton(
                    icon: _isDownloading
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.cyan, strokeWidth: 2))
                        : Icon(_isLocal ? Icons.delete_outline : Icons.downloading, size: 32, color: _isLocal ? Colors.redAccent : Colors.white),
                    tooltip: _isLocal ? 'Remove Download' : 'Download for Offline',
                    onPressed: _isDownloading ? null : (_isLocal ? _promptDelete : _downloadEbook),
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white24, height: 40),
            
            // Metadata
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_bookmarkStr != null) ...[
                    const Text('Current Bookmark:', style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 4),
                    Text(_bookmarkStr!, style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 20),
                  ],
                  const Text('File Type:', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 4),
                  Text(
                    widget.ebook.fileUrl.split('?').first.toLowerCase().endsWith('.epub') ? 'EPUB Document' : 'PDF Document',
                    style: const TextStyle(fontSize: 16),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
