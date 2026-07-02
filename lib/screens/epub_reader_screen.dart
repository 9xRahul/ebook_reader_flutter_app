import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:epub_view/epub_view.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';
import '../services/user_prefs_service.dart';
import '../utils/snackbar_utils.dart';

class EpubReaderScreen extends StatefulWidget {
  final String ebookId;
  final String title;
  final String urlOrPath;
  final bool isLocal;

  const EpubReaderScreen({
    super.key,
    required this.ebookId,
    required this.title,
    required this.urlOrPath,
    required this.isLocal,
  });

  @override
  State<EpubReaderScreen> createState() => _EpubReaderScreenState();
}

class _EpubReaderScreenState extends State<EpubReaderScreen> {
  late EpubController _epubController;
  bool _isLoading = true;
  String _errorMessage = '';
  
  late bool _isLocal;
  bool _isDownloading = false;
  bool _isFullscreen = false;
  
  @override
  void initState() {
    super.initState();
    _isLocal = widget.isLocal;
    UserPrefsService.setReadingStatus(widget.ebookId, ReadingStatus.reading);
    _initEpub();
  }

  Future<void> _downloadEbook() async {
    if (_isLocal) return;
    setState(() {
      _isDownloading = true;
    });
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final cleanUrl = widget.urlOrPath.split('?').first.toLowerCase();
      final ext = cleanUrl.endsWith('.epub') ? 'epub' : 'pdf';
      final savePath = '${docDir.path}/${widget.ebookId}.$ext';

      await Dio().download(widget.urlOrPath, savePath);
      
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

  void _toggleFullscreen() {
    setState(() {
      _isFullscreen = !_isFullscreen;
    });
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Future<void> _initEpub() async {
    try {
      File epubFile;
      
      final docDir = await getApplicationDocumentsDirectory();
      final cleanUrl = widget.urlOrPath.split('?').first.toLowerCase();
      final ext = cleanUrl.endsWith('.epub') ? 'epub' : 'pdf';
      final offlineFile = File('${docDir.path}/${widget.ebookId}.$ext');
      
      if (await offlineFile.exists()) {
        epubFile = offlineFile;
        if (!_isLocal) {
          if (mounted) {
            setState(() {
              _isLocal = true;
            });
          }
        }
      } else if (widget.isLocal) {
        epubFile = File(widget.urlOrPath);
      } else {
        // Stream / Fetch from server by caching to a temporary file
        final tempDir = await getTemporaryDirectory();
        final tempPath = '${tempDir.path}/${widget.ebookId}.epub';
        epubFile = File(tempPath);
        
        // If it doesn't exist in temp, fetch it
        if (!await epubFile.exists()) {
          await Dio().download(widget.urlOrPath, tempPath);
        }
      }

      String? lastCfi = await UserPrefsService.getBookmark(widget.ebookId);

      final document = await EpubDocument.openFile(epubFile);
      final totalChapters = document.Chapters?.length ?? 0;

      _epubController = EpubController(
        document: Future.value(document),
        epubCfi: lastCfi, // Automatically jumps to bookmark!
      );

      _epubController.currentValueListenable.addListener(() {
        final val = _epubController.currentValueListenable.value;
        if (val != null && totalChapters > 0 && val.chapterNumber >= totalChapters) {
          UserPrefsService.setReadingStatus(widget.ebookId, ReadingStatus.completed);
        }
      });

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _saveBookmark();
    _epubController.dispose();
    super.dispose();
  }

  Future<void> _saveBookmark() async {
    try {
      final cfi = _epubController.generateEpubCfi();
      if (cfi != null) {
        // BookmarkService only handles String, so this is safe
        await UserPrefsService.saveBookmark(widget.ebookId, cfi);
      }
    } catch (e) {
      // Ignore errors on save
    }
  }

  void _showBookmarksSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF162B34),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return FutureBuilder<List<Map<String, String>>>(
              future: UserPrefsService.getCustomBookmarks(widget.ebookId),
              builder: (context, snapshot) {
                final bookmarks = snapshot.data ?? [];
                return Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.bookmark_add, color: Colors.cyan),
                      title: const Text('Bookmark Current Position', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      onTap: () async {
                        final cfi = _epubController.generateEpubCfi();
                        if (cfi != null) {
                           final currentVal = _epubController.currentValueListenable.value;
                           final chapterTitle = currentVal?.chapter?.Title?.trim() ?? 'Chapter ${currentVal?.chapterNumber ?? 1}';
                           await UserPrefsService.saveCustomBookmark(widget.ebookId, chapterTitle.isEmpty ? 'Bookmark' : chapterTitle, cfi);
                           setSheetState(() {});
                        }
                      },
                    ),
                    const Divider(color: Colors.white24),
                    Expanded(
                      child: bookmarks.isEmpty
                          ? const Center(child: Text('No bookmarks yet.', style: TextStyle(color: Colors.white54)))
                          : ListView.builder(
                              itemCount: bookmarks.length,
                              itemBuilder: (context, index) {
                                final b = bookmarks[index];
                                return ListTile(
                                  title: Text(b['label'] ?? 'Bookmark', style: const TextStyle(color: Colors.white)),
                                  subtitle: const Text('Saved Position', style: TextStyle(color: Colors.white54)),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                    onPressed: () async {
                                      await UserPrefsService.deleteCustomBookmark(widget.ebookId, b['position']!);
                                      setSheetState(() {});
                                    },
                                  ),
                                  onTap: () {
                                    Navigator.pop(sheetContext);
                                    _epubController.gotoEpubCfi(b['position']!);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }


  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isFullscreen,
      onPopInvoked: (didPop) {
        if (didPop) return;
        if (_isFullscreen) {
          _toggleFullscreen();
        }
      },
      child: Scaffold(
        appBar: _isFullscreen
            ? null
            : AppBar(
                title: _isLoading
                    ? Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white))
                    : ValueListenableBuilder(
                        valueListenable: _epubController.currentValueListenable,
                        builder: (context, value, child) {
                          final position = value?.chapter?.Title?.trim() ?? '';
                          final display = position.isEmpty ? widget.title : '${widget.title} - $position';
                          return Text(display, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white), overflow: TextOverflow.ellipsis);
                        },
                      ),
                backgroundColor: const Color(0xFF162B34),
                foregroundColor: Colors.white,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.fullscreen, color: Colors.white),
                    tooltip: 'Full Screen',
                    onPressed: _toggleFullscreen,
                  ),
                  IconButton(
            icon: const Icon(Icons.bookmarks_outlined, color: Colors.white),
            tooltip: 'Bookmarks',
            onPressed: _showBookmarksSheet,
          ),
          IconButton(
            icon: _isDownloading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Icon(_isLocal ? Icons.download_done : Icons.downloading, color: _isLocal ? Colors.green : Colors.white),
            tooltip: _isLocal ? 'Downloaded' : 'Download for Offline',
            onPressed: _isLocal || _isDownloading ? null : _downloadEbook,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage.isNotEmpty
              ? Center(child: Text(_errorMessage, style: const TextStyle(color: Colors.red)))
              : EpubView(
                  controller: _epubController,
                ),
      ),
    );
  }
}
