import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:device_info_plus/device_info_plus.dart';
import '../models/ebook.dart';

class ApiService {
  static late String baseUrl;

  static Future<void> initBaseUrl() async {
    if (kReleaseMode) {
      baseUrl = 'http://YOUR_PROD_URL/api';
    } else {
      if (Platform.isAndroid) {
        final DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
        final AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
        
        if (androidInfo.isPhysicalDevice) {
          // Physical device over USB requires adb reverse tcp:3000 tcp:3000
          baseUrl = 'http://127.0.0.1:3000/api';
        } else {
          // Emulator can natively access host localhost
          baseUrl = 'http://10.0.2.2:3000/api';
        }
      } else {
        baseUrl = 'http://127.0.0.1:3000/api';
      }
    }
  }

  static Future<List<Ebook>> fetchEbooks() async {
    final response = await http.get(Uri.parse('$baseUrl/ebooks'));
    final prefs = await SharedPreferences.getInstance();

    if (response.statusCode == 200) {
      final Map<String, dynamic> body = jsonDecode(response.body);
      if (body['success'] == true) {
        final List<dynamic> data = body['data'];
        await prefs.setString('cached_ebooks', jsonEncode(data));
        return data.map((json) => Ebook.fromJson(json)).toList();
      } else {
        throw Exception(body['message']);
      }
    } else {
      throw Exception('Failed to load ebooks');
    }
  }

  static Future<List<Ebook>> getCachedEbooks() async {
    final prefs = await SharedPreferences.getInstance();
    final cachedStr = prefs.getString('cached_ebooks');
    if (cachedStr != null) {
      final List<dynamic> data = jsonDecode(cachedStr);
      return data.map((json) => Ebook.fromJson(json)).toList();
    }
    return [];
  }

  static Future<List<Ebook>> searchEbooks(String query) async {
    final response = await http.get(Uri.parse('$baseUrl/ebooks/search?q=$query'));

    if (response.statusCode == 200) {
      final Map<String, dynamic> body = jsonDecode(response.body);
      if (body['success'] == true) {
        final List<dynamic> data = body['data'];
        return data.map((json) => Ebook.fromJson(json)).toList();
      } else {
        throw Exception(body['message']);
      }
    } else {
      throw Exception('Failed to search ebooks');
    }
  }

  static Future<void> deleteEbook(String id) async {
    final response = await http.delete(Uri.parse('$baseUrl/ebooks/$id'));

    if (response.statusCode == 200) {
      final Map<String, dynamic> body = jsonDecode(response.body);
      if (body['success'] != true) {
        throw Exception(body['message']);
      }
    } else {
      throw Exception('Failed to delete ebook');
    }
  }

  static Future<void> uploadEbook({
    required String title,
    required String author,
    required String filePath,
    required String coverPath,
  }) async {
    var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/ebooks'));
    
    request.fields['title'] = title;
    request.fields['author'] = author;

    // Helper to determine media type from extension
    MediaType getMediaType(String path) {
      final ext = path.split('.').last.toLowerCase();
      if (ext == 'pdf') return MediaType('application', 'pdf');
      if (ext == 'epub') return MediaType('application', 'epub+zip');
      if (ext == 'png') return MediaType('image', 'png');
      if (ext == 'jpg' || ext == 'jpeg') return MediaType('image', 'jpeg');
      if (ext == 'webp') return MediaType('image', 'webp');
      if (ext == 'gif') return MediaType('image', 'gif');
      return MediaType('application', 'octet-stream');
    }

    request.files.add(await http.MultipartFile.fromPath(
      'file', 
      filePath,
      contentType: getMediaType(filePath),
    ));
    request.files.add(await http.MultipartFile.fromPath(
      'cover_image', 
      coverPath,
      contentType: getMediaType(coverPath),
    ));

    var streamedResponse = await request.send();
    var response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 201) {
      final Map<String, dynamic> body = jsonDecode(response.body);
      if (body['success'] != true) {
        throw Exception(body['message']);
      }
    } else {
      final Map<String, dynamic> body = jsonDecode(response.body);
      throw Exception(body['message'] ?? 'Failed to upload ebook');
    }
  }
}
