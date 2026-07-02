import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import '../services/user_prefs_service.dart';
import '../utils/snackbar_utils.dart';

class PdfReaderScreen extends StatefulWidget {
  final String ebookId;
  final String title;
  final String urlOrPath;
  final bool isLocal;

  const PdfReaderScreen({
    super.key,
    required this.ebookId,
    required this.title,
    required this.urlOrPath,
    required this.isLocal,
  });

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  final GlobalKey<SfPdfViewerState> _pdfViewerKey = GlobalKey();
  late PdfViewerController _pdfViewerController;
  bool _isBookmarkLoaded = false;
  
  late bool _isLocal;
  late String _currentPath;
  bool _isDownloading = false;
  bool _isCheckingLocal = true;
  bool _isFullscreen = false;

  @override
  void initState() {
    super.initState();
    _isLocal = widget.isLocal;
    _currentPath = widget.urlOrPath;
    UserPrefsService.setReadingStatus(widget.ebookId, ReadingStatus.reading);
    _pdfViewerController = PdfViewerController();
    _checkIfLocal();
  }

  Future<void> _checkIfLocal() async {
    if (_isLocal) {
      if (mounted) {
        setState(() {
          _isCheckingLocal = false;
        });
      }
      return;
    }
    
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final cleanUrl = widget.urlOrPath.split('?').first.toLowerCase();
      final ext = cleanUrl.endsWith('.epub') ? 'epub' : 'pdf';
      final offlineFile = File('${docDir.path}/${widget.ebookId}.$ext');
      
      if (await offlineFile.exists()) {
        _isLocal = true;
        _currentPath = offlineFile.path;
      }
    } catch (e) {
      // Ignore
    }
    
    if (mounted) {
      setState(() {
        _isCheckingLocal = false;
      });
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
        _currentPath = savePath;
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

  Future<void> _handleDocumentLoaded(PdfDocumentLoadedDetails details) async {
    // Attempt to jump to last read position
    if (!_isBookmarkLoaded) {
      String? lastPage = await UserPrefsService.getBookmark(widget.ebookId);
      if (lastPage != null && int.tryParse(lastPage) != null) {
        _pdfViewerController.jumpToPage(int.parse(lastPage));
      }
      _isBookmarkLoaded = true;
    }
  }

  Future<void> _handlePageChanged(PdfPageChangedDetails details) async {
    // Auto-save current page as bookmark
    await UserPrefsService.saveBookmark(widget.ebookId, details.newPageNumber.toString());
    
    if (details.newPageNumber >= _pdfViewerController.pageCount && _pdfViewerController.pageCount > 0) {
      await UserPrefsService.setReadingStatus(widget.ebookId, ReadingStatus.completed);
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
                      title: const Text('Bookmark Current Page', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      onTap: () async {
                        final currentPage = _pdfViewerController.pageNumber.toString();
                        await UserPrefsService.saveCustomBookmark(widget.ebookId, 'Page $currentPage', currentPage);
                        setSheetState(() {});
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
                                  subtitle: Text('Page ${b['position']}', style: const TextStyle(color: Colors.white54)),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                                    onPressed: () async {
                                      await UserPrefsService.deleteCustomBookmark(widget.ebookId, b['position']!);
                                      setSheetState(() {});
                                    },
                                  ),
                                  onTap: () {
                                    Navigator.pop(sheetContext);
                                    _pdfViewerController.jumpToPage(int.parse(b['position']!));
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

  void _showJumpToPageDialog() {
    final TextEditingController pageController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Jump to Page', style: TextStyle(color: Colors.white)),
          content: TextField(
            controller: pageController,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Page Number',
              labelStyle: TextStyle(color: Colors.white70),
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.cyan)),
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.cyan),
              onPressed: () {
                final page = int.tryParse(pageController.text);
                if (page != null && page > 0 && page <= _pdfViewerController.pageCount) {
                  _pdfViewerController.jumpToPage(page);
                  Navigator.pop(dialogContext);
                } else {
                  SnackbarUtils.show(context, 'Invalid page number');
                }
              },
              child: const Text('Go', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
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
                title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                backgroundColor: const Color(0xFF162B34),
                foregroundColor: Colors.white,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.input, color: Colors.white),
                    tooltip: 'Jump to Page',
                    onPressed: _showJumpToPageDialog,
                  ),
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
      body: _isCheckingLocal
          ? const Center(child: CircularProgressIndicator(color: Colors.cyan))
          : (_isLocal
              ? SfPdfViewer.file(
                  File(_currentPath),
                  key: _pdfViewerKey,
                  controller: _pdfViewerController,
                  onDocumentLoaded: _handleDocumentLoaded,
                  onPageChanged: _handlePageChanged,
                )
              : SfPdfViewer.network(
                  _currentPath,
                  key: _pdfViewerKey,
                  controller: _pdfViewerController,
                  onDocumentLoaded: _handleDocumentLoaded,
                  onPageChanged: _handlePageChanged,
                )),
      ),
    );
  }
}
