import 'dart:io';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/api_service.dart';
import '../utils/snackbar_utils.dart';

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _authorController = TextEditingController();
  
  String? _ebookPath;
  String? _coverPath;
  bool _isUploading = false;

  Future<void> _pickEbookFile() async {
    FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'epub'],
    );
    if (result != null) {
      setState(() {
        _ebookPath = result.files.single.path;
      });
    }
  }

  Future<void> _pickCoverImage() async {
    FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.image,
    );
    if (result != null) {
      setState(() {
        _coverPath = result.files.single.path;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_ebookPath == null || _coverPath == null) {
      SnackbarUtils.show(context, 'Please select both an ebook file and a cover image.');
      return;
    }

    setState(() {
      _isUploading = true;
    });

    try {
      await ApiService.uploadEbook(
        title: _titleController.text,
        author: _authorController.text,
        filePath: _ebookPath!,
        coverPath: _coverPath!,
      );
      if (mounted) {
        SnackbarUtils.show(context, 'Upload successful!');
        Navigator.pop(context, true); // Return true to refresh list in BLoC
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
        showDialog(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              backgroundColor: const Color(0xFF1E1E1E),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Upload Failed', style: TextStyle(color: Colors.white)),
              content: const Text('There was a problem uploading your book. Please check your connection and try again.', style: TextStyle(color: Colors.white70)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.cyan, foregroundColor: Colors.black),
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    _submit();
                  },
                  child: const Text('Try Again'),
                ),
              ],
            );
          },
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        width: 500, // max width for the dialog
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Custom App Bar for Dialog
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Add to Library', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Flexible(
              child: _isUploading
                  ? Padding(
                      padding: const EdgeInsets.all(48.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CircularProgressIndicator(color: Colors.cyan),
                          const SizedBox(height: 16),
                          const Text('Uploading your book... Please wait', style: TextStyle(color: Colors.cyan, fontSize: 16)),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(24.0),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Book Details', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.cyan, fontWeight: FontWeight.bold)),
                            const Divider(color: Colors.white24),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _titleController,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Title',
                                labelStyle: const TextStyle(color: Colors.white70),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                enabledBorder: OutlineInputBorder(borderSide: const BorderSide(color: Colors.white24), borderRadius: BorderRadius.circular(8)),
                                filled: true,
                                fillColor: Colors.black26,
                              ),
                              validator: (value) => value == null || value.isEmpty ? 'Required' : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _authorController,
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Author',
                                labelStyle: const TextStyle(color: Colors.white70),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                enabledBorder: OutlineInputBorder(borderSide: const BorderSide(color: Colors.white24), borderRadius: BorderRadius.circular(8)),
                                filled: true,
                                fillColor: Colors.black26,
                              ),
                              validator: (value) => value == null || value.isEmpty ? 'Required' : null,
                            ),
                            const SizedBox(height: 24),
                            Text('Files', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.cyan, fontWeight: FontWeight.bold)),
                            const Divider(color: Colors.white24),
                            const SizedBox(height: 16),
                            _coverPath != null
                                ? Stack(
                                    children: [
                                      Container(
                                        height: 150,
                                        width: double.infinity,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: Colors.cyan),
                                          image: DecorationImage(
                                            image: FileImage(File(_coverPath!)),
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 8,
                                        right: 8,
                                        child: CircleAvatar(
                                          backgroundColor: Colors.black54,
                                          child: IconButton(
                                            icon: const Icon(Icons.edit, color: Colors.white),
                                            onPressed: _pickCoverImage,
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                : ListTile(
                                    shape: RoundedRectangleBorder(
                                      side: const BorderSide(color: Colors.white24),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    tileColor: Colors.black26,
                                    leading: const Icon(Icons.image, color: Colors.cyan),
                                    title: const Text('Select Cover Image', style: TextStyle(color: Colors.white)),
                                    trailing: ElevatedButton(
                                      style: ElevatedButton.styleFrom(backgroundColor: Colors.cyan, foregroundColor: Colors.white),
                                      onPressed: _pickCoverImage,
                                      child: const Text('Browse'),
                                    ),
                                  ),
                            const SizedBox(height: 16),
                            ListTile(
                              shape: RoundedRectangleBorder(
                                side: const BorderSide(color: Colors.white24),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              tileColor: Colors.black26,
                              leading: const Icon(Icons.picture_as_pdf, color: Colors.cyan),
                              title: Text(
                                _ebookPath != null ? _ebookPath!.split(r'\').last.split('/').last : 'Select PDF/EPUB',
                                style: const TextStyle(color: Colors.white),
                              ),
                              trailing: ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.cyan, foregroundColor: Colors.white),
                                onPressed: _pickEbookFile,
                                child: const Text('Browse'),
                              ),
                            ),
                            const SizedBox(height: 32),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                backgroundColor: Colors.cyan,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              onPressed: _submit,
                              child: const Text('UPLOAD BOOK', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
