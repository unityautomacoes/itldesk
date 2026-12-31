import 'dart:convert';

// Address book backup file. Kept free of Flutter and app imports so the parsing
// and merging rules can be tested on their own.

const _kBackupFormat = 'unitydesk-address-book';
const _kBackupVersion = 1;

// Saved passwords ("password" and "hash") are left out on purpose: the file is
// plain text and either of them is enough to connect to the device.
const _kPeerFields = [
  'username',
  'hostname',
  'platform',
  'alias',
  'note',
  'forceAlwaysRelay',
  'rdpPort',
  'rdpUsername',
  'loginName',
  'device_group_name',
];

/// Splits what the user typed into tag names. Only a comma or a period starts a
/// new tag, so "Nova Tag" is a single one.
List<String> splitTagNames(String text) => text
    .split(RegExp(r'[,.]'))
    .map((e) => e.trim().replaceAll(RegExp(r'\s+'), ' '))
    .where((e) => e.isNotEmpty)
    .toSet()
    .toList();

class AbBackupBook {
  final String name;
  final bool personal;

  /// Tag name -> color, null when the color is unknown.
  final Map<String, int?> tags;
  final List<Map<String, dynamic>> peers;

  AbBackupBook({
    required this.name,
    required this.personal,
    required this.tags,
    required this.peers,
  });

  /// What this backup has and the address book does not. Devices that already
  /// exist are never part of the result, so restoring cannot change them.
  AbBackupBook missingFrom(
      {required Iterable<String> peerIds, required Iterable<String> tagNames}) {
    final ids = peerIds.toSet();
    final names = tagNames.toSet();
    return AbBackupBook(
      name: name,
      personal: personal,
      tags: Map.fromEntries(tags.entries.where((e) => !names.contains(e.key))),
      peers: peers.where((e) => !ids.contains(e['id'])).toList(),
    );
  }
}

Map<String, dynamic>? _cleanPeer(dynamic peer) {
  if (peer is! Map) return null;
  final rawId = peer['id'];
  if (rawId is! String) return null;
  final id = rawId.replaceAll(RegExp(r'\s'), '');
  if (id.isEmpty) return null;
  final res = <String, dynamic>{'id': id};
  for (final key in _kPeerFields) {
    final value = peer[key];
    if (value is String && value.isNotEmpty) {
      res[key] = value;
    }
  }
  final tags = peer['tags'];
  res['tags'] = tags is List ? tags.whereType<String>().toSet().toList() : [];
  return res;
}

String encodeAbBackup(List<AbBackupBook> books, {required DateTime createdAt}) {
  return const JsonEncoder.withIndent('  ').convert({
    'format': _kBackupFormat,
    'version': _kBackupVersion,
    'created_at': createdAt.toUtc().toIso8601String(),
    'address_books': books
        .map((b) => {
              'name': b.name,
              'personal': b.personal,
              'tags': b.tags.entries
                  .map((e) => {'name': e.key, 'color': e.value})
                  .toList(),
              'peers': b.peers
                  .map(_cleanPeer)
                  .whereType<Map<String, dynamic>>()
                  .toList(),
            })
        .toList(),
  });
}

/// Throws a [FormatException] when [text] is not a backup made by this app.
List<AbBackupBook> decodeAbBackup(String text) {
  final json = jsonDecode(text);
  if (json is! Map ||
      json['format'] != _kBackupFormat ||
      json['version'] != _kBackupVersion ||
      json['address_books'] is! List) {
    throw const FormatException('not an address book backup');
  }
  final books = <AbBackupBook>[];
  for (final book in json['address_books']) {
    if (book is! Map || book['name'] is! String || book['peers'] is! List) {
      throw const FormatException('invalid address book in backup');
    }
    final tags = <String, int?>{};
    if (book['tags'] is List) {
      for (final tag in book['tags']) {
        if (tag is Map && tag['name'] is String && tag['name'].isNotEmpty) {
          tags[tag['name']] = tag['color'] is int ? tag['color'] : null;
        }
      }
    }
    final peers = <String, Map<String, dynamic>>{};
    for (final raw in book['peers']) {
      final peer = _cleanPeer(raw);
      if (peer == null) continue;
      peers.putIfAbsent(peer['id'], () => peer);
      for (final tag in peer['tags']) {
        tags.putIfAbsent(tag, () => null);
      }
    }
    books.add(AbBackupBook(
      name: book['name'],
      personal: book['personal'] == true,
      tags: tags,
      peers: peers.values.toList(),
    ));
  }
  return books;
}
