import 'package:flutter/services.dart';
import 'package:keyvault/src/rust/api/vault.dart';
import 'package:keyvault/src/vault_core.dart';

const _channel = MethodChannel('app.keyvault/hardware');

class HardwareAssertion {
  const HardwareAssertion({
    required this.credentialId,
    required this.hmacSecret,
    required this.salt,
  });

  final Uint8List credentialId;
  final Uint8List hmacSecret;
  final Uint8List salt;
}

Future<Map<String, dynamic>> hardwareStatus() async {
  try {
    final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>('status');
    return {
      'nfcPresent': raw?['nfcPresent'] == true,
      'nfcEnabled': raw?['nfcEnabled'] == true,
      'usbPresent': raw?['usbPresent'] == true,
    };
  } catch (_) {
    return {'nfcPresent': false, 'nfcEnabled': false, 'usbPresent': false};
  }
}

Future<void> cancelHardwareWait() async {
  try {
    await _channel.invokeMethod<void>('cancel');
  } catch (_) {}
}

Future<HardwareAssertion> runHardwareCtap({
  required VaultCore core,
  required String kind,
  required String transport,
  Uint8List? credentialId,
  Uint8List? salt,
  String pin = '',
}) async {
  var command = core.hardwareCtapStart(
    kind,
    credentialId ?? Uint8List(0),
    salt ?? Uint8List(0),
  );
  while (true) {
    final response = await _transceive(transport, command);
    late final CtapStepView step;
    try {
      step = core.hardwareCtapFeed(response, pin);
    } catch (error) {
      throw Exception(error.toString());
    }
    if (step.done) {
      return HardwareAssertion(
        credentialId: step.credentialId,
        hmacSecret: step.hmacSecret,
        salt: core.hardwareCtapSalt(),
      );
    }
    command = step.command;
  }
}

Future<Uint8List> _transceive(String transport, Uint8List command) async {
  try {
    final response = await _channel.invokeMethod<Uint8List>('transceive', {
      'transport': transport,
      'command': command,
      'timeoutMs': 30000,
    });
    if (response == null || response.isEmpty) {
      throw Exception('hardware_unsupported');
    }
    return response;
  } on PlatformException catch (error) {
    throw Exception(error.code);
  } on MissingPluginException {
    throw Exception('hardware_unsupported');
  }
}
