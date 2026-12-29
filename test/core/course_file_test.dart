import 'package:coretaqwa/core/files/course_file.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const id = '1AbCdEfGhIjKlMnOpQrStUvWxYz_-012345';

  test('finds the file in links from Google Drive', () {
    for (final link in [
      'https://drive.google.com/file/d/$id/view?usp=sharing',
      'drive.google.com/file/d/$id',
      'https://drive.google.com/file/u/1/d/$id/view',
      'https://drive.google.com/open?id=$id',
      'https://drive.google.com/uc?export=download&id=$id',
      ' https://drive.usercontent.google.com/download?id=$id ',
    ]) {
      expect(driveIdFromLink(link), id, reason: link);
    }
  });

  test('refuses folders, documents and other sites', () {
    for (final link in [
      '',
      id,
      'https://drive.google.com/drive/folders/$id',
      'https://docs.google.com/document/d/$id/edit',
      'https://evil.example/file/d/$id/view',
      'https://drive.google.com.evil.example/file/d/$id',
      'ftp://drive.google.com/file/d/$id',
      'https://drive.google.com/open?id=%E0%A4%A',
      'https://drive.google.com/file/d/short/view',
    ]) {
      expect(driveIdFromLink(link), isNull, reason: link);
    }
  });

  test('suggests a title from the name of a file', () {
    const file = ChosenFile(name: 'My_book.v2.PDF', path: 'x', bytes: 1);
    expect(file.title, 'My book.v2');
    expect(file.ending, 'pdf');
  });
}
