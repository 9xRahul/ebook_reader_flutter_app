import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'dart:async';
import '../utils/snackbar_utils.dart';
import '../services/api_service.dart';

import '../bloc/ebook_bloc.dart';
import '../bloc/ebook_event.dart';
import '../bloc/ebook_state.dart';
import '../models/ebook.dart';
import 'upload_screen.dart';
import '../services/user_prefs_service.dart';
import 'about_document_screen.dart';
import 'package:cached_network_image/cached_network_image.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _deletingBooks = {};
  Timer? _debounce;
  String _currentFilter = 'All'; // 'All', 'Favorites', 'Reading Now', 'To Read', 'Have Read'
  String _fileTypeFilter = 'All'; // 'All', 'EPUB', 'PDF'
  String _sortOrder = 'Recent'; // 'Recent', 'Title', 'Author'

  @override
  void initState() {
    super.initState();
  }

  void _searchEbooks(String query) {
    if (query.isEmpty) {
      context.read<EbookBloc>().add(FetchEbooks());
    } else {
      context.read<EbookBloc>().add(SearchEbooks(query));
    }
  }

  Future<String> _getLocalPath(Ebook ebook) async {
    final docDir = await getApplicationDocumentsDirectory();
    final cleanUrl = ebook.fileUrl.split('?').first.toLowerCase();
    final ext = cleanUrl.endsWith('.epub') ? 'epub' : 'pdf';
    return '${docDir.path}/${ebook.id}.$ext';
  }

  Future<bool> _isDownloaded(Ebook ebook) async {
    final path = await _getLocalPath(ebook);
    return File(path).exists();
  }

  void _openAboutDocument(Ebook ebook) async {
    bool isLocal = await _isDownloaded(ebook);
    String path = await _getLocalPath(ebook);
    
    if (!mounted) return;
    
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AboutDocumentScreen(
          ebook: ebook,
          isLocal: isLocal,
          localPath: path,
        ),
      ),
    );
    
    // Refresh the UI to reflect any changes in favorites/status
    setState(() {});
  }

  Widget _buildCoverImage(Ebook ebook) {
    if (ebook.coverImageUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: ebook.coverImageUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        placeholder: (context, url) => const Center(child: CircularProgressIndicator(color: Colors.cyan)),
        errorWidget: (context, url, error) => const Icon(Icons.book, size: 50),
      );
    }

    final cleanUrl = ebook.fileUrl.split('?').first.toLowerCase();
    if (cleanUrl.endsWith('.pdf')) {
      return CachedNetworkImage(
        imageUrl: cleanUrl.replaceAll('.pdf', '.jpg'),
        fit: BoxFit.cover,
        width: double.infinity,
        placeholder: (context, url) => const Center(child: CircularProgressIndicator(color: Colors.cyan)),
        errorWidget: (context, url, error) => const Icon(Icons.picture_as_pdf, size: 50),
      );
    }

    return const Center(child: Icon(Icons.book, size: 50, color: Colors.grey));
  }

  Widget _buildShelfRow(List<Ebook> rowBooks) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                height: 16,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF8B5A2B), // Lighter wood on top
                      Color(0xFF5C3317), // Darker wood underneath
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.6), blurRadius: 10, offset: const Offset(0, 5))
                  ],
                  border: const Border(
                    top: BorderSide(color: Color(0xFFC19A6B), width: 1.5), // Highlight
                    bottom: BorderSide(color: Color(0xFF3B1E08), width: 3), // Shadow edge
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(3, (index) {
                    if (index < rowBooks.length) {
                      return _buildBookOnShelf(rowBooks[index]);
                    } else {
                      return const SizedBox(width: 90);
                    }
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: List.generate(3, (index) {
              if (index < rowBooks.length) {
                return SizedBox(
                  width: 90,
                  child: Column(
                    children: [
                      Text(
                        rowBooks[index].title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70, 
                          fontSize: 12, 
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              } else {
                return const SizedBox(width: 90);
              }
            }),
          ),
        ],
      ),
    );
  }

  Future<void> _promptDeleteFromDatabase(Ebook ebook) async {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF162B34),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Delete Book', style: TextStyle(color: Colors.white)),
          content: Text('Are you sure you want to permanently delete "${ebook.title}" from the database?', style: const TextStyle(color: Colors.white70)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                setState(() {
                  _deletingBooks.add(ebook.id);
                });
                try {
                  await ApiService.deleteEbook(ebook.id);
                  // Clean up local file if it exists
                  final docDir = await getApplicationDocumentsDirectory();
                  final cleanUrl = ebook.fileUrl.split('?').first.toLowerCase();
                  final ext = cleanUrl.endsWith('.epub') ? 'epub' : 'pdf';
                  final file = File('${docDir.path}/${ebook.id}.$ext');
                  if (await file.exists()) {
                    await file.delete();
                  }
                  
                  if (mounted) {
                    setState(() {
                      _deletingBooks.remove(ebook.id);
                    });
                    context.read<EbookBloc>().add(FetchEbooks());
                    SnackbarUtils.show(context, 'Book deleted from database.');
                  }
                } catch (e) {
                  if (mounted) {
                    setState(() {
                      _deletingBooks.remove(ebook.id);
                    });
                    SnackbarUtils.show(context, 'Failed to delete book: $e', isError: true);
                  }
                }
              },
              child: const Text('Delete', style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        );
      },
    );
  }


  Widget _buildBookOnShelf(Ebook ebook) {
    return GestureDetector(
      onTap: () => _openAboutDocument(ebook),
      onLongPress: () => _promptDeleteFromDatabase(ebook),
      child: Hero(
        tag: 'book_cover_${ebook.id}',
        child: Container(
          width: 90,
          height: 135,
          decoration: BoxDecoration(
            color: Colors.black26,
            boxShadow: [
              BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 6, offset: const Offset(3, 3)),
            ],
            borderRadius: const BorderRadius.only(topRight: Radius.circular(4), bottomRight: Radius.circular(4)),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(topRight: Radius.circular(4), bottomRight: Radius.circular(4)),
                  child: _buildCoverImage(ebook),
                ),
              ),
              Positioned(
                left: 0, top: 0, bottom: 0, width: 4,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [Colors.black.withOpacity(0.4), Colors.transparent]),
                  ),
                ),
              ),
              Positioned(
                top: 4, left: 4,
                child: _deletingBooks.contains(ebook.id)
                    ? Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.6),
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox(
                          width: 18, height: 18,
                          child: CircularProgressIndicator(color: Colors.redAccent, strokeWidth: 2),
                        ),
                      )
                    : GestureDetector(
                        onTap: () => _promptDeleteFromDatabase(ebook),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.6),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.delete_forever,
                            color: Colors.redAccent,
                            size: 18,
                          ),
                        ),
                      ),
              ),
              FutureBuilder<bool>(
                future: UserPrefsService.isFavorite(ebook.id),
                builder: (context, favSnap) {
                  if (favSnap.data == true) {
                    return const Positioned(
                      top: 4, right: 4,
                      child: Icon(Icons.star, color: Colors.amber, size: 20),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
              FutureBuilder<ReadingStatus>(
                future: UserPrefsService.getReadingStatus(ebook.id),
                builder: (context, statusSnap) {
                  if (statusSnap.data == ReadingStatus.reading) {
                    return const Positioned(
                      bottom: 4, right: 4,
                      child: Icon(Icons.sync, color: Colors.cyan, size: 20),
                    );
                  } else if (statusSnap.data == ReadingStatus.completed) {
                    return const Positioned(
                      bottom: 4, right: 4,
                      child: Icon(Icons.done_all, color: Colors.green, size: 20),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Filter books based on the drawer selection
  Future<List<Ebook>> _filterBooks(List<Ebook> books) async {
    List<Ebook> filtered = [];
    
    // Apply Drawer Filter
    for (var book in books) {
      if (_currentFilter == 'Favorites') {
        if (await UserPrefsService.isFavorite(book.id)) filtered.add(book);
      } else if (_currentFilter == 'Reading Now') {
        if (await UserPrefsService.getReadingStatus(book.id) == ReadingStatus.reading) filtered.add(book);
      } else if (_currentFilter == 'To Read') {
        if (await UserPrefsService.getReadingStatus(book.id) == ReadingStatus.unread) filtered.add(book);
      } else if (_currentFilter == 'Have Read') {
        if (await UserPrefsService.getReadingStatus(book.id) == ReadingStatus.completed) filtered.add(book);
      } else if (_currentFilter == 'Downloaded') {
        if (await _isDownloaded(book)) filtered.add(book);
      } else {
        filtered.add(book);
      }
    }

    // Apply File Type Filter
    if (_fileTypeFilter != 'All') {
      filtered = filtered.where((book) {
        final cleanUrl = book.fileUrl.split('?').first.toLowerCase();
        if (_fileTypeFilter == 'EPUB') return cleanUrl.endsWith('.epub');
        if (_fileTypeFilter == 'PDF') return cleanUrl.endsWith('.pdf');
        return true;
      }).toList();
    }
    
    // Apply Sort Order
    if (_sortOrder == 'Title') {
      filtered.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    } else if (_sortOrder == 'Author') {
      filtered.sort((a, b) => a.author.toLowerCase().compareTo(b.author.toLowerCase()));
    } else { // 'Recent'
      filtered.sort((a, b) {
        try {
           final dateA = DateTime.parse(a.uploadDate);
           final dateB = DateTime.parse(b.uploadDate);
           return dateB.compareTo(dateA); // Descending
        } catch (_) {
           return 0;
        }
      });
    }

    return filtered;
  }

  void _showNetworkErrorDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF162B34),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Connection Error', style: TextStyle(color: Colors.white)),
          content: Text('Failed to connect to the server.\n\n$message', style: const TextStyle(color: Colors.white70)),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                context.read<EbookBloc>().add(LoadCachedEbooks());
                setState(() {
                  _currentFilter = 'Downloaded';
                });
              },
              child: const Text('Offline Reading', style: TextStyle(color: Colors.cyan)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                context.read<EbookBloc>().add(FetchEbooks());
              },
              child: const Text('Retry', style: TextStyle(color: Colors.amber)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDrawerItem(IconData icon, String title) {
    return ListTile(
      leading: Icon(icon, color: _currentFilter == title ? Colors.cyan : Colors.white70),
      title: Text(
        title,
        style: TextStyle(
          color: _currentFilter == title ? Colors.cyan : Colors.white,
          fontWeight: _currentFilter == title ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      onTap: () {
        setState(() {
          _currentFilter = title;
        });
        Navigator.pop(context); // Close drawer
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_currentFilter == 'All' ? 'Books & documents' : _currentFilter),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              // Toggle search bar visibility or show modal (keeping simple for now)
            },
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(context).appBarTheme.backgroundColor),
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Image.asset(
                  'assets/logo.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
            _buildDrawerItem(Icons.sync, 'Reading Now'),
            _buildDrawerItem(Icons.menu_book, 'All'),
            _buildDrawerItem(Icons.star_border, 'Favorites'),
            _buildDrawerItem(Icons.watch_later_outlined, 'To Read'),
            _buildDrawerItem(Icons.done_all, 'Have Read'),
            _buildDrawerItem(Icons.download_done, 'Downloaded'),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: Theme.of(context).cardColor,
                hintText: 'Search...',
                hintStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear, color: Colors.white54),
                  onPressed: () {
                    _searchController.clear();
                    _searchEbooks('');
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: _searchEbooks,
              onChanged: _searchEbooks,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                DropdownButton<String>(
                  value: _fileTypeFilter,
                  dropdownColor: const Color(0xFF162B34),
                  style: const TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold),
                  icon: const Icon(Icons.filter_list, color: Colors.cyan, size: 20),
                  underline: const SizedBox(),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() {
                        _fileTypeFilter = newValue;
                      });
                    }
                  },
                  items: <String>['All', 'EPUB', 'PDF'].map<DropdownMenuItem<String>>((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value == 'All' ? 'All Formats' : value),
                    );
                  }).toList(),
                ),
                DropdownButton<String>(
                  value: _sortOrder,
                  dropdownColor: const Color(0xFF162B34),
                  style: const TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold),
                  icon: const Icon(Icons.sort, color: Colors.cyan, size: 20),
                  underline: const SizedBox(),
                  onChanged: (String? newValue) {
                    if (newValue != null) {
                      setState(() {
                        _sortOrder = newValue;
                      });
                    }
                  },
                  items: <String>['Recent', 'Title', 'Author'].map<DropdownMenuItem<String>>((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text('Sort: $value'),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          Expanded(
            child: BlocConsumer<EbookBloc, EbookState>(
              listener: (context, state) {
                if (state is EbookError) {
                  _showNetworkErrorDialog(state.message);
                }
              },
              builder: (context, state) {
                if (state is EbookLoading) {
                  return const Center(child: CircularProgressIndicator(color: Colors.cyan));
                } else if (state is EbookError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.wifi_off, size: 64, color: Colors.white24),
                        const SizedBox(height: 16),
                        const Text('No Internet Connection', style: TextStyle(color: Colors.white54, fontSize: 18, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.cyan, foregroundColor: Colors.black),
                          onPressed: () => context.read<EbookBloc>().add(FetchEbooks()),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  );
                } else if (state is EbookLoaded) {
              return FutureBuilder<List<Ebook>>(
                future: _filterBooks(state.ebooks),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Colors.cyan));
                  
                  final filteredBooks = snapshot.data!;
                      if (filteredBooks.isEmpty) {
                        String emptyMessage = 'No books found in this category.';
                        IconData emptyIcon = Icons.auto_stories;

                        if (_searchController.text.isNotEmpty) {
                          emptyMessage = 'No books found matching your search.';
                          emptyIcon = Icons.search_off;
                        } else if (_currentFilter == 'Downloaded') {
                          emptyMessage = 'No books downloaded yet.';
                          emptyIcon = Icons.download_done;
                        } else if (_currentFilter == 'Favorites') {
                          emptyMessage = 'No favorite books yet.';
                          emptyIcon = Icons.star_border;
                        } else if (_currentFilter == 'Reading Now') {
                          emptyMessage = 'Not reading anything right now.';
                          emptyIcon = Icons.sync;
                        } else if (_currentFilter == 'Have Read') {
                          emptyMessage = 'No completed books yet.';
                          emptyIcon = Icons.done_all;
                        } else if (_currentFilter == 'To Read') {
                          emptyMessage = 'No books in your To Read list.';
                          emptyIcon = Icons.watch_later_outlined;
                        }

                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(emptyIcon, size: 64, color: Colors.white24),
                              const SizedBox(height: 16),
                              Text(
                                emptyMessage,
                                style: const TextStyle(color: Colors.white54, fontSize: 18, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        );
                      }

                      int rowCount = (filteredBooks.length / 3).ceil();

                      return ListView.builder(
                        itemCount: rowCount,
                        itemBuilder: (context, index) {
                          int startIndex = index * 3;
                          List<Ebook> rowBooks = [];
                          for (int i = 0; i < 3; i++) {
                            if (startIndex + i < filteredBooks.length) {
                              rowBooks.add(filteredBooks[startIndex + i]);
                            }
                          }
                          return _buildShelfRow(rowBooks);
                        },
                      );
                    },
                  );
                } else if (state is EbookEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.search_off, size: 64, color: Colors.white24),
                        SizedBox(height: 16),
                        Text(
                          'No books found matching your search.',
                          style: TextStyle(color: Colors.white54, fontSize: 18, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await showDialog(
            context: context,
            builder: (context) => const UploadScreen(),
          );
          if (result == true) {
            context.read<EbookBloc>().add(FetchEbooks());
          }
        },
        backgroundColor: Colors.cyan,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}
