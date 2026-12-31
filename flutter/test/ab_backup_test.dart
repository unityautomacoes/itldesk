import 'package:flutter_hbb/common/ab_backup.dart';
import 'package:flutter_test/flutter_test.dart';

AbBackupBook _book() => AbBackupBook(
      name: 'My address book',
      personal: true,
      tags: {'Nova Tag': 0xFF112233, 'Loja': null},
      peers: [
        {
          'id': '111',
          'alias': 'Do backup',
          'password': 'segredo',
          'hash': 'segredo-hash',
          'tags': ['Nova Tag'],
        },
        {'id': '222', 'alias': 'Caixa', 'tags': <String>[]},
      ],
    );

void main() {
  group('splitTagNames', () {
    test('keeps a compound name as one tag', () {
      expect(splitTagNames('Nova Tag'), ['Nova Tag']);
      expect(splitTagNames('  Posto   Itabela '), ['Posto Itabela']);
    });

    test('splits only on comma and period', () {
      expect(splitTagNames('Nova Tag, Loja Um.Caixa'),
          ['Nova Tag', 'Loja Um', 'Caixa']);
      expect(splitTagNames('Loja; Caixa'), ['Loja; Caixa']);
    });

    test('drops empty and repeated names', () {
      expect(splitTagNames('A,, B., A'), ['A', 'B']);
      expect(splitTagNames(' , . '), isEmpty);
    });
  });

  group('backup', () {
    test('round trip keeps devices and tags but no passwords', () {
      final text = encodeAbBackup([_book()], createdAt: DateTime(2026));
      expect(text.contains('segredo'), isFalse);
      final book = decodeAbBackup(text).single;
      expect(book.personal, isTrue);
      expect(book.tags, {'Nova Tag': 0xFF112233, 'Loja': null});
      expect(book.peers.map((e) => e['id']), ['111', '222']);
      expect(book.peers.first['alias'], 'Do backup');
      expect(book.peers.first['tags'], ['Nova Tag']);
    });

    test('restoring leaves out what already exists', () {
      final missing =
          _book().missingFrom(peerIds: ['111', '999'], tagNames: ['Nova Tag']);
      expect(missing.peers.map((e) => e['id']), ['222']);
      expect(missing.tags.keys, ['Loja']);
    });

    test('repeated and invalid devices are dropped', () {
      final book = decodeAbBackup('{"format":"unitydesk-address-book",'
              '"version":1,"address_books":[{"name":"x","peers":['
              '{"id":"1 2","alias":"a","tags":["T"]},{"id":"12","alias":"b"},'
              '{"id":""},{"id":5},"y"]}]}')
          .single;
      expect(book.peers.single['id'], '12');
      expect(book.peers.single['alias'], 'a');
      expect(book.tags, {'T': null});
    });

    test('rejects other files', () {
      for (final text in ['', 'abc', '[]', '{}', '{"format":"other"}']) {
        expect(() => decodeAbBackup(text), throwsFormatException);
      }
    });
  });
}
