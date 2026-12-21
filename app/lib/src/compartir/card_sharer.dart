import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'share_card.dart';

abstract interface class CardSharer {
  Future<void> share(Uint8List png, {required String text});

  /// Shares [text] alone, so a link in it shows its preview card.
  Future<void> shareText(String text);

  Future<void> shareFile(
    Uint8List bytes, {
    required String name,
    required String mimeType,
  });
}

/// Shares through the system share sheet. Each file is written to a folder
/// of its own and deleted when the share call returns; [purge] sweeps what a
/// crash or the share plugin's own copy left at the next start.
class SystemCardSharer implements CardSharer {
  const SystemCardSharer({
    this._temp = getTemporaryDirectory,
    this._send = _shareFile,
  });

  static const _folder = 'mirador_compartir';
  static const _staging = 'share_plus';

  final Future<Directory> Function() _temp;
  final Future<void> Function(XFile file, String? text) _send;

  static Future<void> _shareFile(XFile file, String? text) =>
      Share.shareXFiles([file], text: text);

  @override
  Future<void> share(Uint8List png, {required String text}) =>
      _share(png, name: 'mirador.png', mimeType: 'image/png', text: text);

  @override
  Future<void> shareText(String text) => Share.share(text);

  @override
  Future<void> shareFile(
    Uint8List bytes, {
    required String name,
    required String mimeType,
  }) => _share(bytes, name: name, mimeType: mimeType);

  Future<void> _share(
    Uint8List bytes, {
    required String name,
    required String mimeType,
    String? text,
  }) async {
    final folder = Directory('${(await _temp()).path}/$_folder');
    await folder.create(recursive: true);
    final file = File('${folder.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    try {
      await _send(XFile(file.path, mimeType: mimeType, name: name), text);
    } finally {
      if (file.existsSync()) await file.delete();
    }
  }

  /// Deletes the files earlier shares left in the app's temporary folder.
  Future<void> purge() async {
    final temp = await _temp();
    for (final name in [_folder, _staging]) {
      final dir = Directory('${temp.path}/$name');
      if (!dir.existsSync()) continue;
      try {
        await dir.delete(recursive: true);
      } on FileSystemException catch (e) {
        debugPrint('[share] could not delete ${dir.path}: $e');
      }
    }
  }
}

Future<void> showShareCard(BuildContext context, ShareCardData data) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ShareCardSheet(data: data),
    );

class ShareCardSheet extends StatefulWidget {
  const ShareCardSheet({required this.data, super.key});

  final ShareCardData data;

  @override
  State<ShareCardSheet> createState() => _ShareCardSheetState();
}

class _ShareCardSheetState extends State<ShareCardSheet> {
  final _boundary = GlobalKey();
  var _busy = false;

  Future<Uint8List> _png() async {
    final boundary =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  Future<void> _share() async {
    final sharer = context.read<CardSharer>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await sharer.share(await _png(), text: widget.data.texto);
      if (mounted) navigator.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('No pudimos compartir la imagen.')),
      );
    }
  }

  Future<void> _shareLink() async {
    final sharer = context.read<CardSharer>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await sharer.shareText(widget.data.texto);
      if (mounted) navigator.pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('No pudimos compartir el enlace.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Así se verá', style: text.titleLarge),
            ),
            const SizedBox(height: 12),
            Semantics(
              label: widget.data.texto,
              excludeSemantics: true,
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: context.ck.border),
                    borderRadius: BorderRadius.circular(CkRadius.md),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(CkRadius.md),
                    child: FittedBox(
                      child: RepaintBoundary(
                        key: _boundary,
                        child: ShareCard(data: widget.data),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            CkButton(
              label: 'Compartir imagen',
              icon: Icons.share_outlined,
              fullWidth: true,
              onPressed: _busy ? null : _share,
            ),
            if (widget.data.enlace != null) ...[
              const SizedBox(height: 8),
              CkButton(
                label: 'Compartir enlace',
                icon: Icons.link,
                variant: CkButtonVariant.secondary,
                fullWidth: true,
                onPressed: _busy ? null : _shareLink,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
