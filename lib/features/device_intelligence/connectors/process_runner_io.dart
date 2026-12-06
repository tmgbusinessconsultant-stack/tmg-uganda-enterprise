import 'dart:io';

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
  try {
    final res = await Process.run(executable, args);
    return LocalProcessResult(
      res.exitCode,
      (res.stdout ?? '').toString().trim(),
      (res.stderr ?? '').toString().trim(),
    );
  } catch (e) {
    return LocalProcessResult(127, '', e.toString());
  }
}

bool localFileExists(String path) => File(path).existsSync();
