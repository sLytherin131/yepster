import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final e2eeServiceProvider = Provider<E2eeService>((ref) => E2eeService());

class E2eeService {
  final _storage = const FlutterSecureStorage();
  final _x25519 = X25519();
  final _aesGcm = AesGcm.with256bits();

  static const _privateKeyKey = 'e2ee_private_key';

  /// 1. Generate & Save Key Pair (returns Public Key as base64)
  Future<String> generateAndSaveKeyPair() async {
    final keyPair = await _x25519.newKeyPair();

    // Save private key bytes (raw) to secure storage
    final privateKeyBytes = await keyPair.extractPrivateKeyBytes();
    await _storage.write(
      key: _privateKeyKey,
      value: base64Encode(privateKeyBytes),
    );

    final publicKey = await keyPair.extractPublicKey();
    return base64Encode(publicKey.bytes);
  }

  /// Check if we have a key pair stored locally
  Future<bool> hasKeyPair() async {
    return await _storage.containsKey(key: _privateKeyKey);
  }

  /// Get My Key Pair
  Future<SimpleKeyPair> _getMyKeyPair() async {
    final privateKeyBase64 = await _storage.read(key: _privateKeyKey);
    if (privateKeyBase64 == null) {
      throw Exception('Private key not found. Need to generate.');
    }
    final privateKeyBytes = base64Decode(privateKeyBase64);
    return await _x25519.newKeyPairFromSeed(privateKeyBytes);
  }

  /// Compute Shared Secret (ECDH)
  Future<SecretKey> _getSharedSecret(String otherPublicKeyBase64) async {
    final myKeyPair = await _getMyKeyPair();
    final otherPublicKeyBytes = base64Decode(otherPublicKeyBase64);
    final otherPublicKey =
        SimplePublicKey(otherPublicKeyBytes, type: KeyPairType.x25519);

    return await _x25519.sharedSecretKey(
      keyPair: myKeyPair,
      remotePublicKey: otherPublicKey,
    );
  }

  /// Encrypt String for 1:1 using ECDH Shared Secret
  Future<String> encryptDirectMessage(
      String text, String otherPublicKeyBase64) async {
    final sharedSecret = await _getSharedSecret(otherPublicKeyBase64);

    // Convert text to bytes
    final messageBytes = utf8.encode(text);

    // Encrypt
    final secretBox = await _aesGcm.encrypt(
      messageBytes,
      secretKey: sharedSecret,
    );

    // Serialize to base64 bundle: nonce:mac:ciphertext
    final bundle = [
      base64Encode(secretBox.nonce),
      base64Encode(secretBox.mac.bytes),
      base64Encode(secretBox.cipherText),
    ].join(':');

    return bundle;
  }

  /// Decrypt String for 1:1 using ECDH Shared Secret
  Future<String> decryptDirectMessage(
      String bundle, String otherPublicKeyBase64) async {
    final parts = bundle.split(':');
    if (parts.length != 3) {
      throw Exception('Invalid ciphertext bundle');
    }

    final nonce = base64Decode(parts[0]);
    final mac = Mac(base64Decode(parts[1]));
    final cipherText = base64Decode(parts[2]);

    final sharedSecret = await _getSharedSecret(otherPublicKeyBase64);

    final secretBox = SecretBox(cipherText, nonce: nonce, mac: mac);
    final clearTextBytes = await _aesGcm.decrypt(
      secretBox,
      secretKey: sharedSecret,
    );

    return utf8.decode(clearTextBytes);
  }

  // --- For Group Chats ---

  /// Generate random AES key for Group Chat
  Future<SecretKey> generateGroupKey() async {
    return await _aesGcm.newSecretKey();
  }

  /// Export SecretKey to base64 so we can encrypt it using SharedSecret
  Future<String> exportSecretKey(SecretKey key) async {
    final bytes = await key.extractBytes();
    return base64Encode(bytes);
  }

  /// Import base64 to SecretKey
  SecretKey importSecretKey(String base64Key) {
    return SecretKey(base64Decode(base64Key));
  }

  /// Encrypt the group AES key for a specific user using ECDH shared secret
  Future<String> encryptGroupKeyForUser(
      SecretKey groupKey, String userPublicKeyBase64) async {
    final groupKeyBase64 = await exportSecretKey(groupKey);
    // Encrypt the exported base64 group key like a normal string
    return await encryptDirectMessage(groupKeyBase64, userPublicKeyBase64);
  }

  /// Decrypt the group AES key provided by someone else
  Future<SecretKey> decryptGroupKeyFromUser(
      String encryptedGroupKeyBundle, String senderPublicKeyBase64) async {
    final groupKeyBase64 = await decryptDirectMessage(
        encryptedGroupKeyBundle, senderPublicKeyBase64);
    return importSecretKey(groupKeyBase64);
  }

  /// Encrypt a group message using the Group AES key
  Future<String> encryptGroupMessage(String text, SecretKey groupKey) async {
    final messageBytes = utf8.encode(text);
    final secretBox = await _aesGcm.encrypt(
      messageBytes,
      secretKey: groupKey,
    );
    final bundle = [
      base64Encode(secretBox.nonce),
      base64Encode(secretBox.mac.bytes),
      base64Encode(secretBox.cipherText),
    ].join(':');
    return bundle;
  }

  /// Decrypt a group message using the Group AES key
  Future<String> decryptGroupMessage(String bundle, SecretKey groupKey) async {
    final parts = bundle.split(':');
    if (parts.length != 3) {
      throw Exception('Invalid ciphertext bundle');
    }

    final nonce = base64Decode(parts[0]);
    final mac = Mac(base64Decode(parts[1]));
    final cipherText = base64Decode(parts[2]);

    final secretBox = SecretBox(cipherText, nonce: nonce, mac: mac);
    final clearTextBytes = await _aesGcm.decrypt(
      secretBox,
      secretKey: groupKey,
    );
    return utf8.decode(clearTextBytes);
  }
}
