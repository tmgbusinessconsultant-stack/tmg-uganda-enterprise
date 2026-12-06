import 'dart:typed_data';

class LocalProcessResult {
  final int exitCode;
  final String stdout;
  final String stderr;
  const LocalProcessResult(this.exitCode, this.stdout, this.stderr);
}

Future<LocalProcessResult> runLocalCommand(
  String executable,
  List<String> args,
) async {
  return const LocalProcessResult(
    127,
    '',
    'Local CLI bridge unavailable in Web browser runtime.',
  );
}

bool localFileExists(String path) => false;

Future<Uint8List?> readLocalFileBytes(String path) async => null;
