library;

import 'package:compartilhado/modelos.dart';

import '../dominio/repositorio_inspecoes.dart';

/// Inspecoes de DEMONSTRACAO.
///
/// Nao sao registros de campo reais. Existem porque a hospedagem gratuita usa
/// disco efemero: o arquivo do SQLite some quando a instancia reinicia, e um
/// banco vazio faz a tela de inspecoes parecer quebrada para quem abre o
/// aplicativo pela primeira vez.
///
/// Os casos sao doencas e pragas que de fato atacam citros na regiao, com
/// texto no tom que um tecnico escreveria na visita.
List<Inspecao> inspecoesDeDemonstracao(DateTime agora) => [
      Inspecao(
        id: '',
        talhaoId: 't1',
        dataHora: agora.subtract(const Duration(hours: 6)),
        severidade: Severidade.critica,
        observacao: 'Suspeita de greening em tres plantas na linha 7. Folhas '
            'com mosqueado assimetrico e frutos pequenos e tortos, alguns com '
            'semente abortada. Marcar coleta para analise e isolar as plantas.',
      ),
      Inspecao(
        id: '',
        talhaoId: 't2',
        dataHora: agora.subtract(const Duration(days: 1, hours: 3)),
        severidade: Severidade.critica,
        observacao: 'Cancro citrico confirmado em duas plantas na divisa. '
            'Lesoes salientes com halo amarelo em folha e fruto. Erradicar as '
            'plantas afetadas e desinfetar a ferramenta antes do proximo '
            'talhao.',
      ),
      Inspecao(
        id: '',
        talhaoId: 't3',
        dataHora: agora.subtract(const Duration(days: 2, hours: 5)),
        severidade: Severidade.atencao,
        observacao: 'Gomose no tronco de quatro pes, com exsudacao de resina '
            'acima do ponto de enxertia. Solo encharcado na baixada do talhao. '
            'Raspar a lesao, pincelar calda e rever o escoamento da agua.',
      ),
      Inspecao(
        id: '',
        talhaoId: 't4',
        dataHora: agora.subtract(const Duration(days: 3, hours: 2)),
        severidade: Severidade.atencao,
        observacao: 'Pinta preta nos frutos da bordadura, com pontuacoes '
            'escuras deprimidas. Incidencia baixa, concentrada na face mais '
            'sombreada. Programar pulverizacao e recolher fruto caido.',
      ),
      Inspecao(
        id: '',
        talhaoId: 't1',
        dataHora: agora.subtract(const Duration(days: 4, hours: 7)),
        severidade: Severidade.normal,
        observacao: 'Cochonilha pontual em dois pes, com fumagina leve nas '
            'folhas baixeiras. Presenca de formiga subindo pelo tronco. '
            'Acompanhar na proxima visita, sem controle quimico por enquanto.',
      ),
      Inspecao(
        id: '',
        talhaoId: 't2',
        dataHora: agora.subtract(const Duration(days: 5, hours: 4)),
        severidade: Severidade.normal,
        observacao: 'Talhao sadio na caminhada de hoje. Folhagem verde, carga '
            'de fruto boa e nenhuma armadilha com psilideo. Umidade do solo '
            'adequada depois da chuva da madrugada.',
      ),
    ];

/// Preenche o banco **somente quando ele esta vazio**. Com qualquer inspecao
/// gravada, nao faz nada, para nunca atropelar registro de verdade.
int semearSeVazio(RepositorioInspecoes inspecoes, {DateTime? agora}) {
  if (inspecoes.listar().isNotEmpty) return 0;

  final semente = inspecoesDeDemonstracao(agora ?? DateTime.now());
  for (final inspecao in semente) {
    inspecoes.cadastrar(inspecao);
  }

  return semente.length;
}
