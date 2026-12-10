library;

import 'dart:io';
import 'dart:math' as math;

import 'package:compartilhado/modelos.dart';
import 'package:sqlite3/sqlite3.dart';

import '../dominio/repositorio_inspecoes.dart';

const String caminhoBancoPadrao = 'dados/biosolar.db';

const String _esquema = '''
CREATE TABLE IF NOT EXISTS inspecoes (
  id TEXT PRIMARY KEY,
  talhao_id TEXT NOT NULL,
  data_hora TEXT NOT NULL,
  severidade TEXT NOT NULL,
  observacao TEXT NOT NULL,
  latitude REAL,
  longitude REAL,
  caminho_foto TEXT
)
''';

class RepositorioSqlite implements RepositorioInspecoes {

  RepositorioSqlite(String caminho)
      : _banco = _abrir(caminho) {
    _banco.execute(_esquema);
  }

  RepositorioSqlite.emMemoria() : _banco = sqlite3.openInMemory() {
    _banco.execute(_esquema);
  }

  final Database _banco;

  final math.Random _sorteio = math.Random();

  static Database _abrir(String caminho) {
    File(caminho).parent.createSync(recursive: true);
    return sqlite3.open(caminho);
  }

  String _novoId() {
    final agora = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final sufixo = _sorteio.nextInt(1 << 20).toRadixString(36).padLeft(4, '0');
    return '$agora$sufixo';
  }

  @override
  Inspecao cadastrar(Inspecao inspecao) {
    final gravada = Inspecao(
      id: _novoId(),
      talhaoId: inspecao.talhaoId,
      dataHora: inspecao.dataHora,
      severidade: inspecao.severidade,
      observacao: inspecao.observacao,
      latitude: inspecao.latitude,
      longitude: inspecao.longitude,
      caminhoFoto: inspecao.caminhoFoto,
    );

    _banco.execute(
      'INSERT INTO inspecoes (id, talhao_id, data_hora, severidade, '
      'observacao, latitude, longitude, caminho_foto) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      _parametros(gravada),
    );
    return gravada;
  }

  @override
  Inspecao? atualizar(Inspecao inspecao) {
    _banco.execute(
      'UPDATE inspecoes SET talhao_id = ?, data_hora = ?, severidade = ?, '
      'observacao = ?, latitude = ?, longitude = ?, caminho_foto = ? '
      'WHERE id = ?',
      [..._parametros(inspecao).skip(1), inspecao.id],
    );
    return _banco.updatedRows == 0 ? null : inspecao;
  }

  @override
  List<Inspecao> listar({
    String? talhaoId,
    Severidade? severidade,
    DateTime? de,
    DateTime? ate,
  }) {
    final condicoes = <String>[];
    final valores = <Object?>[];

    if (talhaoId != null) {
      condicoes.add('talhao_id = ?');
      valores.add(talhaoId);
    }
    if (severidade != null) {
      condicoes.add('severidade = ?');
      valores.add(severidade.name);
    }
    if (de != null) {
      condicoes.add('data_hora >= ?');
      valores.add(de.toIso8601String());
    }
    if (ate != null) {
      condicoes.add('data_hora <= ?');
      valores.add(ate.toIso8601String());
    }

    final filtro = condicoes.isEmpty ? '' : 'WHERE ${condicoes.join(' AND ')} ';
    final linhas = _banco.select(
      'SELECT * FROM inspecoes ${filtro}ORDER BY data_hora DESC, id DESC',
      valores,
    );
    return linhas.map(_daLinha).toList();
  }

  @override
  Inspecao? porId(String id) {
    final linhas = _banco.select('SELECT * FROM inspecoes WHERE id = ?', [id]);
    return linhas.isEmpty ? null : _daLinha(linhas.first);
  }

  @override
  void fechar() => _banco.close();

  List<Object?> _parametros(Inspecao i) => [
        i.id,
        i.talhaoId,
        i.dataHora.toIso8601String(),
        i.severidade.name,
        i.observacao,
        i.latitude,
        i.longitude,
        i.caminhoFoto,
      ];

  Inspecao _daLinha(Row linha) => Inspecao(
        id: linha['id'] as String,
        talhaoId: linha['talhao_id'] as String,
        dataHora: DateTime.parse(linha['data_hora'] as String),
        severidade: Severidade.values.byName(linha['severidade'] as String),
        observacao: linha['observacao'] as String,
        latitude: (linha['latitude'] as num?)?.toDouble(),
        longitude: (linha['longitude'] as num?)?.toDouble(),
        caminhoFoto: linha['caminho_foto'] as String?,
      );
}
