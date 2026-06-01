import 'dart:io';
import 'package:googleapis/classroom/v1.dart' as gc;
import 'package:googleapis/drive/v3.dart' as gd;
import 'package:googleapis_auth/googleapis_auth.dart' as gauth;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../../core/constants/app_constants.dart';

// ── Data models ───────────────────────────────────────────────────────────────

class ClassroomCourse {
  final String id;
  final String name;
  final String? section;

  const ClassroomCourse({required this.id, required this.name, this.section});

  String get displayName =>
      section != null && section!.isNotEmpty ? '$name · $section' : name;
}

class ClassroomMaterial {
  final String driveFileId;
  final String title;

  const ClassroomMaterial({required this.driveFileId, required this.title});
}

// ── Service ───────────────────────────────────────────────────────────────────

class GoogleClassroomService {
  final GoogleSignIn _googleSignIn;

  GoogleClassroomService(this._googleSignIn);

  // ── Auth ──────────────────────────────────────────────────────────────────

  Future<http.Client> _getAuthClient() async {
    final googleUser = _googleSignIn.currentUser;
    if (googleUser == null) throw Exception('User is not signed in.');

    // Scopes are declared in GoogleSignIn(scopes: googleScopes) at sign-in
    // time, so they are already granted. canAccessScopes() / requestScopes()
    // are not implemented on iOS and are intentionally skipped here.
    final auth = await googleUser.authentication;
    final accessToken = auth.accessToken;
    if (accessToken == null) throw Exception('Could not retrieve access token.');

    final credentials = gauth.AccessCredentials(
      gauth.AccessToken(
        'Bearer',
        accessToken,
        DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
      null, // no refresh token — GoogleSignIn manages refresh
      googleScopes,
    );

    return gauth.authenticatedClient(http.Client(), credentials);
  }

  // ── Courses ───────────────────────────────────────────────────────────────

  /// Returns all ACTIVE (non-archived) courses the signed-in user is enrolled in.
  Future<List<ClassroomCourse>> getActiveCourses() async {
    final client = await _getAuthClient();
    try {
      final api = gc.ClassroomApi(client);
      final courses = <ClassroomCourse>[];
      String? pageToken;

      do {
        final resp = await api.courses.list(
          courseStates: ['ACTIVE'],
          pageSize: 100,
          pageToken: pageToken,
        );
        for (final c in resp.courses ?? []) {
          if (c.id != null && c.name != null) {
            courses.add(ClassroomCourse(
              id: c.id!,
              name: c.name!,
              section: c.section,
            ));
          }
        }
        pageToken = resp.nextPageToken;
      } while (pageToken != null);

      return courses;
    } finally {
      client.close();
    }
  }

  // ── Materials ─────────────────────────────────────────────────────────────

  /// Returns all Drive-backed PDF/Docs/Slides materials for [courseId].
  Future<List<ClassroomMaterial>> getCourseMaterials(String courseId) async {
    final client = await _getAuthClient();
    try {
      final api = gc.ClassroomApi(client);
      final seen = <String>{};
      final result = <ClassroomMaterial>[];

      // 1 — explicit course materials (Materials tab in Classroom)
      try {
        String? pt;
        do {
          final resp = await api.courses.courseWorkMaterials.list(
            courseId,
            pageSize: 100,
            pageToken: pt,
          );
          for (final m in resp.courseWorkMaterial ?? []) {
            _collectDriveFiles(m.materials, result, seen);
          }
          pt = resp.nextPageToken;
        } while (pt != null);
      } catch (_) {
        // scope missing or no materials — continue
      }

      // 2 — coursework (assignments with attached files)
      try {
        String? pt;
        do {
          final resp = await api.courses.courseWork.list(
            courseId,
            pageSize: 100,
            pageToken: pt,
          );
          for (final cw in resp.courseWork ?? []) {
            _collectDriveFiles(cw.materials, result, seen);
          }
          pt = resp.nextPageToken;
        } while (pt != null);
      } catch (_) {
        // scope missing or no coursework — continue
      }

      return result;
    } finally {
      client.close();
    }
  }

  void _collectDriveFiles(
    List<gc.Material>? materials,
    List<ClassroomMaterial> out,
    Set<String> seen,
  ) {
    for (final mat in materials ?? []) {
      final df = mat.driveFile?.driveFile;
      if (df?.id == null) continue;
      if (!seen.add(df!.id!)) continue; // dedup
      out.add(ClassroomMaterial(
        driveFileId: df.id!,
        title: df.title ?? 'Untitled',
      ));
    }
  }

  // ── Allowed MIME types ────────────────────────────────────────────────────

  /// Only these formats are imported — everything else (images, videos,
  /// zip files, sheets, etc.) is silently skipped.
  static const _kAllowedMimeTypes = {
    'application/pdf',                                                                 // native PDF
    'application/vnd.google-apps.document',                                            // Google Docs
    'application/vnd.google-apps.presentation',                                        // Google Slides
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',         // .docx
    'application/msword',                                                              // legacy .doc
  };

  // Word MIME types require a Drive copy-and-convert step (export() only works
  // on Google Workspace files, not binary Office uploads)
  static const _kWordMimeTypes = {
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/msword',
  };

  // ── Download ──────────────────────────────────────────────────────────────

  /// Downloads [material] from Drive as a PDF into a per-course subfolder.
  /// Returns a relative path like `CourseName/filename.pdf` on success,
  /// or null if the file type is not supported or cannot be accessed.
  Future<String?> downloadAsPdf(
      ClassroomMaterial material, String courseFolderName) async {
    final client = await _getAuthClient();
    try {
      final driveApi = gd.DriveApi(client);

      // 1. Fetch metadata only (no download) to check MIME type
      final meta = await driveApi.files.get(
        material.driveFileId,
        $fields: 'id,name,mimeType',
      ) as gd.File;

      final mimeType = meta.mimeType ?? '';

      // 2. Skip anything that is not a supported document format
      if (!_kAllowedMimeTypes.contains(mimeType)) return null;

      final appDir = await getApplicationDocumentsDirectory();
      final safeFolder =
          courseFolderName.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');
      final safeName =
          material.title.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_');

      // Create the per-course directory if it doesn't exist
      final courseDir = Directory('${appDir.path}/$safeFolder');
      await courseDir.create(recursive: true);

      final filePath = '${courseDir.path}/$safeName.pdf';
      final relativePath = '$safeFolder/$safeName.pdf';

      // 3. Download strategy per MIME type
      if (mimeType == 'application/pdf') {
        final obj = await driveApi.files.get(
          material.driveFileId,
          downloadOptions: gd.DownloadOptions.fullMedia,
        );
        await _writeMedia(obj as gd.Media, filePath);
        return relativePath;
      }

      // .docx / .doc — copy to Google Docs format, export as PDF, delete copy
      if (_kWordMimeTypes.contains(mimeType)) {
        String? copyId;
        try {
          final copy = await driveApi.files.copy(
            gd.File(mimeType: 'application/vnd.google-apps.document'),
            material.driveFileId,
          );
          copyId = copy.id!;
          final obj = await driveApi.files.export(
            copyId,
            'application/pdf',
            downloadOptions: gd.DownloadOptions.fullMedia,
          );
          await _writeMedia(obj as gd.Media, filePath);
          return relativePath;
        } catch (_) {
          return null;
        } finally {
          if (copyId != null) {
            try { await driveApi.files.delete(copyId); } catch (_) {}
          }
        }
      }

      // Google Docs + Slides — export as PDF directly
      try {
        final obj = await driveApi.files.export(
          material.driveFileId,
          'application/pdf',
          downloadOptions: gd.DownloadOptions.fullMedia,
        );
        await _writeMedia(obj as gd.Media, filePath);
        return relativePath;
      } catch (_) {
        return null;
      }
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<void> _writeMedia(gd.Media media, String filePath) async {
    final file = File(filePath);
    final sink = file.openWrite();
    await media.stream.pipe(sink);
    await sink.flush();
    await sink.close();
  }
}
