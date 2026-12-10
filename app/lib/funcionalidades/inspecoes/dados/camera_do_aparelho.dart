library;

import 'package:image_picker/image_picker.dart';

import '../../../nucleo/falhas.dart';
import '../dominio/contratos.dart';

const Map<String, String> _tiposPorExtensao = {
  '.png': 'image/png',
  '.webp': 'image/webp',
};

class CameraDoAparelho {
  CameraDoAparelho([ImagePicker? seletor]) : _seletor = seletor ?? ImagePicker();

  final ImagePicker _seletor;

  static const int _larguraMaxima = 1600;
  static const int _qualidade = 70;

  Future<FotoLocal?> escolher(OrigemFoto origem) async {
    final XFile? arquivo;
    try {
      arquivo = await _seletor.pickImage(
        source: origem == OrigemFoto.camera
            ? ImageSource.camera
            : ImageSource.gallery,

        maxWidth: _larguraMaxima.toDouble(),
        imageQuality: _qualidade,
      );
    } catch (_) {

      throw FalhaRecurso(origem == OrigemFoto.camera
          ? 'Sem acesso à câmera. A inspeção pode ser salva sem foto.'
          : 'Sem acesso às fotos do aparelho. '
              'A inspeção pode ser salva sem foto.');
    }

    if (arquivo == null) return null;

    final nome = arquivo.name.toLowerCase();
    final tipo = _tiposPorExtensao.entries
            .where((e) => nome.endsWith(e.key))
            .map((e) => e.value)
            .firstOrNull ??
        'image/jpeg';

    return FotoLocal(bytes: await arquivo.readAsBytes(), tipo: tipo);
  }
}
