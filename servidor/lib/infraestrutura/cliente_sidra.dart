library;

import 'dart:convert';

import 'package:compartilhado/modelos.dart';
import 'package:http/http.dart' as http;

import '../dominio/fonte_producao.dart';

class FalhaProducao implements Exception {
  const FalhaProducao(this.mensagem);

  final String mensagem;

  @override
  String toString() => mensagem;
}

/// Consulta a Producao Agricola Municipal do IBGE pela API do SIDRA.
///
/// Tabela 5457, que traz area colhida, quantidade produzida e rendimento
/// medio por municipio. O periodo pedido e `last`, entao a safra mais nova
/// publicada pelo IBGE entra sozinha, sem ninguem trocar o ano na mao.
class ClienteSidra implements FonteProducao {
  ClienteSidra({
    http.Client? cliente,
    this.municipio = municipioPadrao,
    this.nomeDoMunicipio = nomePadrao,
    this.validade = validadePadrao,
    DateTime Function()? relogio,
  })  : _cliente = cliente ?? http.Client(),
        _agora = relogio ?? DateTime.now;

  /// Capitao Poco, no Para, pelo codigo de municipio do IBGE.
  static const String municipioPadrao = '1502301';
  static const String nomePadrao = 'Capitão Poço, PA';

  /// O dado e anual, entao segurar por meio dia nao envelhece nada.
  static const Duration validadePadrao = Duration(hours: 12);

  static const Duration esperaMaxima = Duration(seconds: 8);

  static const String tabela = '5457';

  /// 214 quantidade produzida, 216 area colhida, 112 rendimento medio.
  static const String variaveis = '214,216,112';

  /// Classificacao 782, produto das lavouras: 40151 laranja, 40152 limao.
  static const String produtos = '40151,40152';

  final http.Client _cliente;
  final DateTime Function() _agora;

  final String municipio;
  final String nomeDoMunicipio;

  final Duration validade;

  ProducaoMunicipal? _guardada;

  Uri get endereco => Uri.parse('https://apisidra.ibge.gov.br/values'
      '/t/$tabela/n6/$municipio/v/$variaveis/p/last/c782/$produtos');

  bool get temCacheValido {
    final guardada = _guardada;
    return guardada != null &&
        _agora().difference(guardada.atualizadaEm) < validade;
  }

  @override
  Future<ProducaoMunicipal> producao() async {

    if (temCacheValido) return _guardada!;

    final http.Response resposta;
    try {
      resposta = await _cliente.get(endereco).timeout(esperaMaxima);
    } catch (_) {
      throw const FalhaProducao('Serviço do IBGE inacessível.');
    }

    if (resposta.statusCode != 200) {
      throw FalhaProducao('Serviço do IBGE respondeu ${resposta.statusCode}.');
    }

    final nova = _daResposta(resposta.body);
    _guardada = nova;
    return nova;
  }

  /// O SIDRA devolve uma lista em que a primeira linha e o cabecalho
  /// descritivo, e nao dado. Valor vem como texto, e pode ser `-`, `..`,
  /// `...` ou `X` quando o municipio nao tem o produto ou o IBGE nao
  /// divulgou o numero.
  ProducaoMunicipal _daResposta(String corpo) {
    try {
      final linhas = (jsonDecode(corpo) as List).cast<Map<String, dynamic>>();

      final dados = linhas.skip(1).toList();
      if (dados.isEmpty) {
        throw const FalhaProducao('O IBGE não devolveu dado para o município.');
      }

      final porProduto = <String, Map<String, double?>>{};
      var ano = 0;

      for (final linha in dados) {
        final produto = linha['D4N'] as String;
        final variavel = linha['D2C'] as String;

        ano = int.tryParse(linha['D3C'] as String? ?? '') ?? ano;

        porProduto
            .putIfAbsent(produto, () => <String, double?>{})[variavel] =
            _numero(linha['V']);
      }

      if (ano == 0) {
        throw const FalhaProducao('O IBGE não informou o ano de referência.');
      }

      return ProducaoMunicipal(
        municipio: nomeDoMunicipio,
        ano: ano,
        culturas: [
          for (final entrada in porProduto.entries)
            CulturaProduzida(
              produto: entrada.key,
              toneladas: entrada.value['214'],
              areaColhidaHa: entrada.value['216'],
              rendimentoKgPorHa: entrada.value['112'],
            ),
        ],
        atualizadaEm: _agora(),
      );
    } on FalhaProducao {
      rethrow;
    } catch (_) {

      throw const FalhaProducao(
          'Resposta do IBGE veio fora do formato esperado.');
    }
  }

  /// Traco, dois pontos e companhia nao sao numero, sao ausencia de dado.
  static double? _numero(Object? valor) =>
      valor is String ? double.tryParse(valor) : null;
}
