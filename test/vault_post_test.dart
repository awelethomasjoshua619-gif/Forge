import 'package:flutter_test/flutter_test.dart';
import 'package:forge/models/vault_post.dart';

void main() {
  test('parses a Vault post without requiring an author id', () {
    final post = VaultPost.fromMap({
      'id': 'post-id',
      'thread_id': 'thread-id',
      'author_alias': '12345678-abcd-4321-abcd-123456789abc',
      'body': 'A private community post',
      'created_at': '2026-11-11T12:00:00.000Z',
      'vault_threads': {'slug': 'mental', 'title': 'Mental wellbeing'},
    });

    expect(post.id, 'post-id');
    expect(post.authorAlias, '123456');
    expect(post.threadSlug, 'mental');
    expect(post.body, 'A private community post');
  });
}
