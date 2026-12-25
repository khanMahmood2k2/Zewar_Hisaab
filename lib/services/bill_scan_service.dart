import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocketbase/pocketbase.dart';
import '../features/auth/auth_screen.dart';
import '../l10n/app_strings.dart';
import '../models/scanned_bill_data.dart';
import 'pocketbase_service.dart';

enum _ScanSource { camera, gallery, pdf }

class BillScanException implements Exception {
  const BillScanException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Lets users upload a jewellery bill/quote photo or PDF and extracts structured
/// fields via the PocketBase Gemini hook (`POST /api/bill/scan`).
class BillScanService {
  BillScanService._();
  static final instance = BillScanService._();

  static const int _maxBytes = 6 * 1024 * 1024; // 6 MB raw limit.
  final _imagePicker = ImagePicker();

  String _mimeForFilename(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  /// Opens a source chooser sheet (Camera, Gallery, PDF), sends the selected
  /// file to PocketBase `/api/bill/scan`, and returns the extracted data.
  ///
  /// Returns `null` if the user cancels. Throws [BillScanException] on failure.
  Future<ScannedBillData?> pickAndScan(BuildContext context) async {
    final s = AppStrings.of(context);
    if (!PocketBaseService.instance.signedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.signInToScanBill)),
      );
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
      );
      if (!context.mounted || !PocketBaseService.instance.signedIn) {
        return null;
      }
    }

    final source = await showModalBottomSheet<_ScanSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                s.scanBillSourceTitle,
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(s.takePhoto),
              onTap: () => Navigator.pop(ctx, _ScanSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(s.pickFromGallery),
              onTap: () => Navigator.pop(ctx, _ScanSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: Text(s.uploadPdfOption),
              onTap: () => Navigator.pop(ctx, _ScanSource.pdf),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (source == null || !context.mounted) return null;

    List<int> bytes;
    String mimeType;
    if (source == _ScanSource.camera || source == _ScanSource.gallery) {
      final file = await _imagePicker.pickImage(
        source: source == _ScanSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      if (file == null) return null;
      bytes = await file.readAsBytes();
      mimeType = _mimeForFilename(file.name);
    } else {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (picked == null) return null;
      bytes = await picked.readAsBytes();
      mimeType = 'application/pdf';
    }

    if (bytes.isEmpty) {
      throw BillScanException(s.scanEmptyFileError);
    }
    if (bytes.length > _maxBytes) {
      throw BillScanException(s.scanFileTooLargeError);
    }
    if (!context.mounted) return null;

    var dialogOpen = true;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text(s.scanningBillLabel)),
            ],
          ),
        ),
      ),
    ).then((_) => dialogOpen = false);

    try {
      final res = await PocketBaseService.instance.pb
          .send(
            '/api/bill/scan',
            method: 'POST',
            body: {
              'fileBase64': base64Encode(bytes),
              'mimeType': mimeType,
            },
          )
          .timeout(const Duration(seconds: 40));

      if (res is Map && res['data'] is Map) {
        final parsed = ScannedBillData.fromJson(
          Map<String, dynamic>.from(res['data'] as Map),
        );
        if (!parsed.hasAnyField) {
          throw BillScanException(s.scanNoFieldsError);
        }
        return parsed;
      }
      throw BillScanException(s.scanFailedError);
    } on BillScanException {
      rethrow;
    } on ClientException catch (e) {
      final msg = e.response['error']?.toString() ??
          e.response['message']?.toString();
      if (msg != null && msg.isNotEmpty) {
        throw BillScanException(msg);
      }
      throw BillScanException(s.scanFailedError);
    } catch (_) {
      throw BillScanException(s.scanFailedError);
    } finally {
      if (dialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
  }
}
