# BioSolar Citrus

Sistema de automação hidro energética para pomares de laranja e limão. Um
servidor em Dart simula a fazenda em tempo real, acompanhando a umidade de cada
talhão e o nível do reservatório, e toma sozinho todas as decisões de irrigação:
liga o aspersor quando o solo seca e executa o bloqueio de emergência
desligando todas as bombas quando a água chega ao nível crítico, recusando
inclusive os comandos manuais enquanto durar o bloqueio. O aplicativo Flutter
apenas exibe o que está acontecendo e envia comandos do operador. **Nenhuma
regra de automação mora no aplicativo.** Se o aplicativo for apagado, a fazenda
continua sendo irrigada corretamente.

**Segundo lugar no HackUFRA**, V Jornada de Tecnologia da Informação.

Solução desenvolvida por Paula Sêmelli Araújo do Amaral, estudante da Universidade Federal Rural da
Amazônia, Campus Capitão Poço, para a Opção 03 do Caderno de Desafio proposto
pela organização do evento.

## Duas fases do projeto

O BioSolar Citrus nasceu no **HackUFRA, em setembro de 2026**, como resposta à
Opção 03 do caderno de desafio: automação hidro energética de pomares, com toda
a decisão de irrigação no servidor e o aplicativo como vitrine. Essa primeira
fase é o que está descrito nas seções de regras de negócio, arquitetura e
balanço hídrico, e continua valendo inteira.

Em **dezembro de 2026** o projeto foi estendido para o trabalho **NAP 02** da
disciplina, que pede um sistema com interface, backend, banco de dados, API
externa e recursos nativos. O que entrou nessa segunda fase:

- **Persistência em SQLite** com o CRUD de inspeções de talhão: cadastro,
  atualização, listagem e listagem com filtros resolvidos no banco, não na
  memória do aplicativo.
- **Duas telas novas**, a lista de inspeções com filtros e o formulário que
  serve a cadastro e edição, somando quatro telas com navegação.
- **Três recursos nativos do aparelho**: câmera com alternativa de galeria,
  geolocalização da visita e notificação local no bloqueio de emergência.
- **Duas APIs externas**, a previsão do tempo da Open-Meteo e a produção
  agrícola do município pelo SIDRA, do IBGE, ambas consumidas pelo servidor,
  com cache, e exibidas no painel.

As regras de automação, a simulação e os limiares do HackUFRA **não foram
alterados** nessa extensão. A previsão do tempo, por exemplo, entra como
recomendação ao operador, e não como decisão automática de irrigar.

### Tecnologias utilizadas

| Camada | O que é usado |
| --- | --- |
| Aplicativo | Flutter 3.44.9, Dart 3.12, `flutter_bloc` para estado, `get_it` para injeção de dependências |
| Recursos nativos | `image_picker`, `geolocator`, `flutter_local_notifications` |
| Servidor | Dart, `shelf` e `shelf_router` para HTTP, `shelf_web_socket` para tempo real, `http` para as APIs externas |
| Banco de dados | SQLite pelo pacote `sqlite3`, arquivo local em `servidor/dados/biosolar.db` |
| Código compartilhado | Pacote `compartilhado`, com os modelos que os dois lados usam |
| APIs externas | Open-Meteo e SIDRA, do IBGE |
| Testes e integração contínua | `test`, `mocktail`, `bloc_test` e GitHub Actions |

### Onde cada requisito do NAP 02 foi atendido

| Requisito | Onde está |
| --- | --- |
| Interface com no mínimo três telas e navegação | Quatro telas: [painel](app/lib/funcionalidades/monitoramento/apresentacao/tela_monitoramento.dart), [histórico](app/lib/funcionalidades/eventos/apresentacao/tela_eventos.dart), [inspeções](app/lib/funcionalidades/inspecoes/apresentacao/tela_inspecoes.dart) e [formulário de inspeção](app/lib/funcionalidades/inspecoes/apresentacao/tela_formulario_inspecao.dart). As rotas nomeadas ficam em [`app/lib/main.dart`](app/lib/main.dart) |
| Backend com API | [`servidor/bin/servidor.dart`](servidor/bin/servidor.dart) e [`servidor/lib/infraestrutura/rotas_http.dart`](servidor/lib/infraestrutura/rotas_http.dart), com o contrato na tabela de rotas da seção de arquitetura |
| Banco de dados com cadastro, atualização, listagem e listagem com filtros | [`servidor/lib/infraestrutura/repositorio_sqlite.dart`](servidor/lib/infraestrutura/repositorio_sqlite.dart), pelo contrato em [`repositorio_inspecoes.dart`](servidor/lib/dominio/repositorio_inspecoes.dart). As quatro operações são `POST /inspecoes`, `PUT /inspecoes/<id>`, `GET /inspecoes` e `GET /inspecoes?talhaoId=&severidade=&de=&ate=`, e o filtro vira cláusula `WHERE` no banco |
| Consumo de pelo menos uma API externa, com uso da informação | Duas: [`cliente_open_meteo.dart`](servidor/lib/infraestrutura/cliente_open_meteo.dart) e [`cliente_sidra.dart`](servidor/lib/infraestrutura/cliente_sidra.dart). O uso está nos cartões de previsão e de produção do painel, incluindo o aviso de adiar a irrigação quando há chuva significativa a caminho |
| No mínimo três recursos nativos do dispositivo | Câmera e galeria em [`camera_do_aparelho.dart`](app/lib/funcionalidades/inspecoes/dados/camera_do_aparelho.dart), geolocalização em [`gps_do_aparelho.dart`](app/lib/funcionalidades/inspecoes/dados/gps_do_aparelho.dart) e notificação local em [`nucleo/notificacoes.dart`](app/lib/nucleo/notificacoes.dart) |

Recusar uma permissão não quebra a tela: a inspeção continua podendo ser salva
sem foto e sem coordenada. No Chrome os três recursos ficam indisponíveis e o
aplicativo segue rodando, porque o navegador é ambiente de validação rápida.

## Como rodar

Precisa do Flutter, que já traz o Dart. Desenvolvido e testado no Flutter
3.44.9 com Dart 3.12. Dois terminais:

```bash
# terminal 1, o servidor
dart pub get -C servidor && dart run servidor/bin/servidor.dart
```

```bash
# terminal 2, o aplicativo
cd app && flutter pub get && flutter run
```

Não há passo de banco de dados. Na primeira execução o servidor cria sozinho a
pasta `servidor/dados/`, o arquivo `biosolar.db` com a tabela de inspeções e a
pasta `dados/fotos/` onde as fotos de campo são gravadas. Tudo isso fica fora do
controle de versão, então um clone novo roda sem nenhum preparo manual.

### No simulador iOS

É o ambiente em que o projeto vem sendo validado, e o único em que dá para
exercitar os três recursos nativos de verdade. Com o Xcode instalado:

```bash
open -a Simulator
```

```bash
cd app && flutter devices
```

```bash
cd app && flutter run -d "iPhone 18 Pro"
```

No simulador o endereço padrão `http://localhost:8080` já alcança o servidor
rodando no mesmo Mac, então não é preciso informar nada. O alvo mínimo do
projeto é iOS 15, que é o que o Xcode 27 aceita. A câmera do simulador é
limitada, por isso o formulário oferece a galeria como alternativa.

### No Chrome

```bash
cd app && flutter run -d chrome
```

É a mesma base de código e serve de plano de contingência e de validação
rápida. Câmera, GPS e notificação não existem no navegador: a tela avisa e
segue funcionando sem eles.

### O servidor

O servidor sobe na porta 8080 e imprime o estado da fazenda a cada ciclo, então
dá para ver a simulação funcionando antes mesmo de abrir o aplicativo. Para
acelerar a simulação desde o início, use `dart run servidor/bin/servidor.dart
--demo`.

O aplicativo aponta para `http://localhost:8080` por padrão, o que serve para
web, desktop e simulador iOS. No emulador Android troque por `10.0.2.2`, e em
celular físico pelo IP da máquina na rede local:

```bash
flutter run --dart-define=SERVIDOR=http://192.168.0.10:8080
```

## Implantação

O servidor roda hospedado para que o APK baixado da release funcione em
qualquer celular com internet, sem depender de um notebook ligado nem de
descobrir o IP da rede local. A hospedagem é o **Render**, pelo plano
gratuito, a partir do [`Dockerfile`](Dockerfile) deste repositório.

O build acontece com a **raiz do repositório como contexto**, e não a pasta
`servidor/`, porque o servidor depende do pacote `compartilhado` por caminho
relativo. A compilação usa `dart build cli`, e não `dart compile exe`, porque
o pacote `sqlite3` usa *build hooks*, que o `compile` não suporta. O `dart
build` produz uma pasta `bundle/` com o executável em `bin/` e as bibliotecas
nativas em `lib/`, incluindo a própria `libsqlite3`, que o executável carrega
por caminho relativo a ele. Por isso o `Dockerfile` copia o bundle inteiro,
com a estrutura preservada, e a imagem final não precisa instalar `libsqlite3`
do sistema: só os certificados, para as chamadas https ao Open-Meteo e ao
SIDRA.

### Subir no Render

1. Entre em [render.com](https://render.com) e conecte a conta do GitHub.
2. **New** e depois **Web Service**, escolhendo este repositório.
3. Em **Language**, selecione **Docker**. O Render encontra o `Dockerfile` na
   raiz sozinho, e o **Root Directory** fica em branco, justamente porque o
   contexto precisa ser a raiz.
4. Em **Instance Type**, escolha **Free**.
5. Nome do serviço: **biosolar-citrus**, que é o que forma o endereço
   `https://biosolar-citrus.onrender.com`. Se escolher outro nome, troque
   também o `SERVIDOR_PADRAO` em
   [`.github/workflows/ci.yaml`](.github/workflows/ci.yaml).
6. **Create Web Service** e espere o primeiro build, que leva alguns minutos.
7. Confira abrindo `https://<o-seu-servico>.onrender.com/telemetria` no
   navegador. Tem que voltar o JSON da fazenda.

Não é preciso configurar nada além disso. O Render injeta a variável `PORT` e
o servidor a lê, caindo em 8080 quando ela não existe, que é o caso do
desenvolvimento local. **Rodar sem Docker continua igual**, com
`dart run servidor/bin/servidor.dart`.

### Hibernação

No plano gratuito a instância hiberna depois de **15 minutos sem tráfego** e
leva perto de um minuto para acordar na requisição seguinte. O aplicativo foi
ajustado para isso: o primeiro contato espera até 75 segundos antes de
declarar o servidor fora do ar, e só depois do primeiro sinal de vida a espera
cai para 10 segundos. Enquanto o servidor acorda, o painel fica no estado de
carregamento em vez de mostrar erro, e a consulta de reserva não empilha
pedidos em cima da que está pendente.

Na apresentação, vale abrir o aplicativo um minuto antes de começar, só para
acordar a instância.

### Banco de demonstração

O disco do plano gratuito é efêmero: o arquivo `dados/biosolar.db` se perde
quando a instância reinicia, e as fotos enviadas junto com ele. Para que a
tela de inspeções não apareça vazia nesse caso, o servidor **semeia o banco
quando ele está vazio** com seis inspeções de demonstração, em
[`semente_demonstracao.dart`](servidor/lib/infraestrutura/semente_demonstracao.dart).

**Esses registros são de demonstração, não são visitas de campo reais.** Os
casos são doenças e pragas que de fato atacam citros, que são greening, cancro
cítrico, gomose, pinta preta e cochonilha, com texto no tom que um técnico
escreveria, para a tela ter conteúdo plausível na apresentação. A semeadura só
roda com o banco vazio e nunca sobrescreve registro existente, então ela some
do caminho assim que houver uma inspeção de verdade gravada.

### Gerar o APK para instalar no celular Android

O endereço do servidor é decidido na compilação, então um APK genérico sai
apontando para `localhost`, que no celular é o próprio celular. Para gerar um
que funcione, dispare a rotina de integração contínua manualmente informando o
endereço:

1. Na aba **Actions** do repositório, escolha o fluxo **CI** e clique em
   **Run workflow**.
2. **Deixe o campo de endereço em branco.** Em branco, o APK sai apontando
   para o servidor hospedado, e é isso que faz ele funcionar em qualquer
   celular com internet.
3. Ao terminar, o APK aparece em **Releases**, com link direto que abre no
   navegador do celular, e também como artefato do run.

Informe um endereço no campo só para apontar o APK para uma máquina da rede
local, por exemplo `http://192.168.0.10:8080`, com o IP saindo de
`ipconfig getifaddr en0` no macOS ou `hostname -I` no Linux. Nesse caso o
celular precisa estar na mesma rede do notebook, e o caminho mais confiável é
**ligar o roteador do celular e conectar o notebook nele**, porque rede de
evento costuma isolar os aparelhos entre si.

## Telas

Painel em operação normal. As faixas de alerta aparecem por cor e por texto, o
gráfico mostra a produção solar prevista ao longo do dia simulado com a hora
atual destacada, e o ponto ao lado do título diz se a telemetria está chegando
pelo canal em tempo real ou pela consulta de reserva:

![Painel em operação normal](docs/painel-normal.png)

Bloqueio de emergência ativo. A tela inteira muda de temperatura com o estado do
reservatório, os botões ficam travados com cadeado e o "Tentar ligar mesmo
assim" existe para provar, na frente da banca, que a recusa vem do servidor e
não da interface:

![Painel com bloqueio de emergência](docs/painel-bloqueio.png)

Histórico de decisões. O bloqueio em vermelho aparece no meio da parede azul
das irrigações automáticas, e cada linha diz se a ação partiu do sistema ou do
operador:

![Histórico de decisões](docs/historico.png)

No celular, que é onde o aplicativo de fato vai ser usado:

![Painel no celular](docs/painel-celular.png)

O painel se ajusta à largura disponível: os talhões ficam em duas colunas a
partir de 700 pixels e em uma só abaixo disso, e acima de 1100 o conteúdo para
de crescer e se centraliza, com o fundo cobrindo a janela inteira.

As imagens acima são da primeira fase. As duas telas que entraram no NAP 02, a
lista de inspeções com filtros e o formulário de cadastro e edição, seguem o
mesmo tema, as mesmas fontes e as mesmas cores, e foram validadas no simulador
iOS e no Chrome. Abaixo do cartão do reservatório, o painel ganhou os cartões
de previsão do tempo e de produção agrícola do município.

### Tipografia

Três famílias, cada uma com um trabalho:

| Fonte | Onde | Por quê |
| --- | --- | --- |
| **Coolvetica** | só no nome do aplicativo | marca, aparece uma vez por tela |
| **Creato Display** | todo o resto da interface | texto de leitura, quatro pesos |
| **Inter** | só nos valores numéricos | **figuras tabulares** |

A Inter fica porque a Creato Display não tem dígitos de largura fixa nem o
recurso `tabularFigures`. Sem isso, o número grande muda de largura a cada
atualização e dança horizontalmente na tela, que é exatamente o que faz um
painel de telemetria parecer instável. Os arquivos das duas primeiras vivem em
`app/assets/fontes`, para o aplicativo não depender de rede.

### Fundo

Uma foto de irrigação em pomar entra como textura, em `app/assets/imagens`,
desenhada cobrindo a tela e fixa, fora da área rolável, então não acompanha a
rolagem. Ela já vem desfocada da origem, o que dispensa filtro em tempo de
execução: não há desfoque calculado por quadro em lugar nenhum.

Por cima vai um véu da cor de fundo do tema, com a opacidade em
`_opacidadeDoVeu`. Os cartões ficam por cima disso, então o contraste dos
números não depende do que está atrás deles.

A opacidade do véu foi escolhida medindo contraste, não a olho, no pior ponto de
fundo atrás do texto terciário, que é o de menor contraste da tela e portanto o
primeiro a sofrer. Com a composição atual, a linha de contexto fica em 4,42 e o
rótulo TALHÕES em 4,52, ambos acima do mínimo de 4,5 do WCAG AA para o rótulo e
muito perto dele na linha de contexto. Baixar o véu derruba esses números
primeiro, então é por eles que se decide o limite.

### Peso dos recursos

Fonte e imagem entram no aplicativo instalado, então valem a mesma atenção que
código. As imagens são servidas no tamanho em que aparecem, e não no tamanho em
que saíram da câmera ou do editor:

| Recurso | Tamanho |
| --- | --- |
| `fundo-irrigacao.jpg` | 118 KB, 788 x 1400 |
| `marca-laranja.png` | 118 KB, PNG por causa da transparência |
| Fontes | 240 KB, cinco arquivos |

O fundo é JPEG porque é foto e fica sob um véu; a marca continua PNG porque
precisa de fundo transparente. Juntos, os recursos somam menos de meio megabyte.

### Por que fundo claro### Por que fundo claro

Este aplicativo é para o produtor usar no campo, no sol, de relance e com uma
mão. Isso manda fundo claro, contraste alto, texto grande, alvo de toque grande
e pouca informação por tela. Tema escuro de sala de controle é bonito no
monitor e ilegível debaixo do sol, então as cores de estado são escuras o
bastante para sobreviver à luz direta, o número de cada talhão tem 52 pixels e
o botão de acionamento ocupa a largura do cartão com 56 pixels de altura, bem
acima dos 48 recomendados para toque.

## Regras de negócio

Todas as decisões vivem em [`servidor/lib/dominio/regras/regras.dart`](servidor/lib/dominio/regras/regras.dart),
como funções puras que recebem o estado e devolvem o estado seguinte. A ligação
entre cada regra e o código que a implementa está na tabela abaixo e nos nomes
dos testes, que citam a regra que provam.

A coluna de origem separa o que o caderno exige do que foi projetado aqui. Onde
o caderno define o comportamento mas não o número, a linha aparece como caderno
com calibragem própria, porque o valor foi escolhido para que a demonstração
funcione e não está no enunciado.

| Código | Regra | Limiar ou detalhe | Origem |
| --- | --- | --- | --- |
| RN01 | Queda natural da umidade | 1,2 ponto por ciclo em talhão sem irrigação | Caderno, taxa calibrada aqui |
| RN02 | Recuperação por irrigação | 3,0 pontos por ciclo com aspersor ligado | Caderno, taxa calibrada aqui |
| RN03 | Consumo do reservatório | 0,40 por bomba ligada por ciclo | Caderno, taxa calibrada aqui |
| RN04 | Irrigação crítica automática | umidade abaixo de 25% aciona o aspersor | Caderno |
| RN05 | Encerramento da irrigação automática | umidade de volta a 45%, acima do gatilho para criar histerese | Caderno, patamar e histerese decididos aqui |
| RN06 | Bloqueio de emergência | reservatório abaixo de 15% desliga todas as bombas | Caderno |
| RN07 | Precedência | o bloqueio tem prioridade absoluta sobre a irrigação crítica | Decisão de projeto |
| RN08 | Recusa de comando manual | durante o bloqueio o servidor responde 409 com o motivo | Decisão de projeto |
| RN09 | Liberação do bloqueio | reservatório de volta a 25% | Decisão de projeto |
| RN10 | Faixas de alerta | verde, amarelo e vermelho, com rótulo escrito junto da cor | Caderno, fronteiras decididas aqui |
| RN11 | Origem do evento | todo evento identifica se foi operador ou sistema | Decisão de projeto |
| RN12 | Captação solar | vazão que acompanha a curva do sol, nula à noite, no pico valendo 1,50 contra os 1,60 que quatro bombas consomem | Decisão de projeto |
| RN13 | Chuva manual | enquanto ligada, o solo ganha 1,5 por ciclo sem aspersor e o reservatório recebe 1,2 por ciclo até o teto de 70% | Decisão de projeto |

O caderno define os dois limiares que importam, 25% de umidade e 15% de
reservatório. Todo o resto, as taxas de queda e recuperação, o consumo por
bomba, o patamar de histerese e as fronteiras de cor, é calibragem feita para
que os cenários aconteçam em tempo de demonstração.

### RN12, por que existe captação solar se o caderno não pediu

O caderno define o consumo do reservatório, mas não diz o que o reabastece. Sem
reposição, depois do primeiro bloqueio o nível ficaria parado para sempre e a
RN09 nunca aconteceria fora dos testes. A captação solar resolve isso e faz o
nome do projeto significar alguma coisa.

A calibragem dela é o coração do comportamento do sistema, e são dois números em
tensão. No pico do dia a captação vale **1,50**, contra os **1,60** que as quatro
bombas consomem juntas: irrigar tudo ao mesmo tempo derruba o reservatório mesmo
ao meio-dia, e é por isso que o bloqueio continua sendo alcançável. Mas a
irrigação é intermitente e a captação só falta à noite, então **na média do dia
ela cobre a manutenção dos quatro talhões** e a fazenda se sustenta.

É essa diferença que separa escassez de colapso. Com a captação abaixo da
manutenção, o sistema entra num estado absorvente: depois do primeiro bloqueio a
janela de irrigação fica curta demais para tirar qualquer talhão do crítico, e o
painel nunca mais sai do vermelho. O **T13** existe para provar que a calibragem
está do lado certo dessa fronteira.

### RN13, modo de chuva

Serve para demonstrar o sistema sob outra condição sem mexer em nenhuma regra.
Enquanto a chuva está ligada, o solo de todos os talhões sobe 1,5 por ciclo em
vez de secar, e o reservatório recebe 1,2 por ciclo **até o teto de 70%**, para
que alguns segundos de chuva não encham a fazenda e esvaziem o cenário.

O que não muda é o mais importante. A irrigação crítica abaixo de 25% continua
valendo durante a chuva, ela apenas não costuma disparar porque o solo não seca;
se ainda assim um talhão cruzar o gatilho, o aspersor liga. O bloqueio de
emergência e a precedência da RN07 seguem intactos, e se a chuva levar o
reservatório até o patamar da RN09 durante um bloqueio, o bloqueio é liberado
pela regra de sempre, sem nenhum caminho especial. Medido em execução: com o
reservatório em 14,4% e bloqueado, a chuva o levou aos 26,6% e a RN09 liberou
sozinha em 16 segundos.

Início e fim da chuva entram no histórico com origem de operador, porque é
comando de operador.

### Contrato da API

| Rota | Para que serve |
| --- | --- |
| `GET /telemetria` | Estado completo da fazenda |
| `POST /bombas/acionar` | `{"bombaId":"b1","ligar":true}`. Responde **409** durante o bloqueio, com o motivo |
| `GET /eventos?limite=&deslocamento=` | Histórico de decisões, paginado |
| `POST /simulacao/velocidade` | `{"acelerada":true}` liga o modo demonstração |
| `POST /simulacao/chuva` | `{"chovendo":true}` liga o modo chuva |
| `POST /simulacao/reset` | Devolve a simulação ao estado inicial |
| `GET /previsao` | Previsão do tempo da fazenda, com cache de 10 minutos |
| `GET /producao` | Produção agrícola do município, com cache de 12 horas |
| `WS /stream` | Empurra a telemetria a cada ciclo |

### Fontes de dados externos

O sistema mistura dado de projeto com dado oficial, e a diferença precisa estar
clara para quem lê a tela:

- **Simulado por projeto**: a umidade de cada talhão, o nível do reservatório, a
  captação solar e o estado das bombas. São o modelo de fazenda descrito no
  balanço hídrico, não medição de pomar real, e o painel diz isso.
- **Oficial, de fonte pública**: a previsão do tempo e a produção agrícola do
  município, com o órgão e o ano de referência escritos junto do número no
  próprio cartão.

Nenhum dado simulado é apresentado como medição real, e nenhum dado oficial
aparece sem a fonte ao lado.

As duas fontes abaixo são consumidas **pelo servidor**, nunca pelo aplicativo,
para concentrar o acesso em um ponto só, não multiplicar chamadas por aparelho
aberto e permitir cache.

| Dado | Órgão e pesquisa | Endereço |
| --- | --- | --- |
| Previsão do tempo por hora de Capitão Poço, PA | Open-Meteo, previsão numérica aberta | `https://api.open-meteo.com/v1/forecast` |
| Produção de laranja e limão de Capitão Poço, PA | IBGE, Produção Agrícola Municipal, tabela 5457 do SIDRA | `https://apisidra.ibge.gov.br/values` |

A consulta ao SIDRA usada é:

```
https://apisidra.ibge.gov.br/values/t/5457/n6/1502301/v/214,216,112/p/last/c782/40151,40152
```

Onde `t` é a tabela, `n6` o município pelo código do IBGE (1502301, Capitão
Poço), `v` as variáveis (214 quantidade produzida, 216 área colhida, 112
rendimento médio), `p/last` a safra mais recente publicada, e `c782` o produto
da lavoura (40151 laranja, 40152 limão). Os códigos saíram dos metadados em
`https://servicodados.ibge.gov.br/api/v3/agregados/5457/metadados` e da API de
localidades em `https://servicodados.ibge.gov.br/api/v1/localidades/municipios`.

O ano de referência e a fonte aparecem no cartão do painel junto com os
números, porque dado oficial sem a fonte ao lado não serve para citar.

## Arquitetura

```
   +--------------------------+
   |   APLICATIVO FLUTTER     |
   |   telas e comandos       |
   +------------+-------------+
                |
         HTTP e WebSocket
                |
   +------------v-------------+
   |    SERVIDOR DART         |
   |  rotas e transporte      |
   +------------+-------------+
                |
   +------------v-------------+
   |   MOTOR DE SIMULACAO     |
   |   tick periodico         |
   +------------+-------------+
                |
   +------------v-------------+
   |   MOTOR DE REGRAS        |
   |   RN01 ate RN12          |
   +------------+-------------+
                |
   +------------v-------------+
   |   ESTADO EM MEMORIA      |
   |   talhoes, reservatorio, |
   |   bombas e eventos       |
   +--------------------------+
```

**Nenhuma decisão acontece no aplicativo.** Ele desenha o que recebe e envia o
que o operador pede, e até a cor de cada indicador vem calculada do servidor. A
prova operacional disso é o botão "Tentar mesmo assim" do painel bloqueado: ele
passa por cima da trava da interface e o servidor recusa mesmo assim, com 409.

```
biosolar_citrus/
|
+-- servidor/
|   +-- bin/servidor.dart            ponto de entrada, simulacao e rotas
|   +-- lib/dominio/regras/          <-- TODAS as decisoes moram aqui
|   +-- lib/dominio/                 contratos do repositorio e das fontes
|   |                                externas de previsao e producao
|   +-- lib/aplicacao/               servico de simulacao, controla o tempo
|   +-- lib/infraestrutura/          rotas HTTP, WebSocket, estado em memoria,
|   |                                SQLite das inspecoes, clientes da
|   |                                Open-Meteo e do SIDRA
|   +-- dados/                       banco e fotos, criados sozinhos, fora do
|   |                                controle de versao
|   +-- test/                        regras, inspecoes, previsao e producao
|
+-- app/
|   +-- lib/nucleo/                  injecao de dependencias, tema, falhas e
|   |                                notificacao local
|   +-- lib/funcionalidades/         monitoramento, eventos e inspecoes, cada
|   |                                um com dominio, dados e apresentacao
|   +-- test/                        testes de bloc
|
+-- compartilhado/
    +-- lib/modelos.dart             contratos usados pelos dois lados
```

A pasta `servidor/lib/dominio/regras/` é a mais importante do repositório. Ela
contém apenas decisões, sem rede e sem interface, e é a primeira coisa a abrir
quando a pergunta for onde está determinada exigência do caderno.

O aplicativo segue a mesma separação por camadas dentro de cada funcionalidade.
Dois detalhes que valem apontar:

- **Leitura e comando são contratos separados.** `LeitorTelemetria`,
  `LeitorEventos` e `EmissorComando` são interfaces distintas, então uma tela
  que só observa não depende de métodos de escrita. O painel não sabe ler
  histórico e a tela de histórico não sabe ler telemetria.
- **A origem do dado fica escondida da tela.** `CanalFazenda` entrega leituras
  vindas do WebSocket ou da consulta REST de reserva, e quem consome não sabe
  nem precisa saber por qual caminho elas chegaram. Foi isso que permitiu trocar
  polling por tempo real sem mudar uma linha de tela.

## Testes

Cento e seis testes no total, executados a cada envio pela rotina de integração
contínua em [`.github/workflows/ci.yaml`](.github/workflows/ci.yaml). As regras
são funções puras, então os testes mais importantes do projeto são também os
mais simples de escrever, sem nenhum objeto falso e sem subir servidor.

| Onde | Quantos | O que cobrem |
| --- | --- | --- |
| `servidor/test/regras_test.dart` | 14 | As regras de automação, T01 a T14 |
| `servidor/test/servico_simulacao_test.dart` | 1 | O ciclo da simulação |
| `servidor/test/inspecoes_test.dart` | 23 | SQLite e rotas de inspeção, inclusive foto |
| `servidor/test/previsao_test.dart` | 14 | Consumo da Open-Meteo e cache |
| `servidor/test/producao_test.dart` | 15 | Consumo do SIDRA e cache |
| `app/test/blocs_test.dart` | 15 | Telemetria, comandos, previsão e produção |
| `app/test/inspecoes_blocs_test.dart` | 24 | Lista, filtros, formulário, câmera e GPS |

As duas APIs externas são testadas com cliente HTTP falso, cobrindo resposta
válida, resposta malformada, erro de rede, serviço fora do ar e o cache
evitando chamada repetida. **Nenhum teste depende de internet**, então a suíte
roda igual na integração contínua e com a máquina desconectada.

Cada linha em um subshell, para poder colar as duas de uma vez a partir da raiz
do repositório:

```bash
(cd servidor && dart test)
```

```bash
(cd app && flutter test)
```

| Teste | O que verifica | Regra |
| --- | --- | --- |
| T01 | A umidade cai a cada ciclo em talhão sem irrigação | RN01 |
| T02 | A umidade sobe a cada ciclo com o aspersor ligado | RN02 |
| T03 | Consumo proporcional às bombas, contra a captação solar | RN03 |
| T04 | A irrigação aciona sozinha ao cruzar o limite crítico | RN04 |
| T05 | A irrigação automática só encerra no patamar de segurança | RN05 |
| T06 | O bloqueio desliga todas as bombas ao cruzar o limite | RN06 |
| T07 | **Reservatório crítico e talhão seco ao mesmo tempo, nenhuma bomba liga** | RN07 |
| T08 | O comando manual é recusado no bloqueio e devolve o motivo | RN08 |
| T09 | O bloqueio só é liberado no patamar de segurança | RN09 |
| T10 | Todo evento identifica corretamente a origem | RN11 |
| T11 | A captação solar segue a curva do sol e nunca compensa a irrigação plena | RN12 |
| T12 | A irrigação manual acima do patamar alerta sem desligar, e alerta uma vez só | RN05 |
| T13 | **Na média do dia a captação cobre a manutenção dos talhões** | RN12 |
| T14 | Durante a chuva o solo sobe sem bomba, e a irrigação crítica continua valendo | RN13 |

O **T07 é o mais valioso da suíte**, porque documenta a precedência entre as duas
regras críticas do desafio, que é o ponto onde a maioria das implementações
falha. O T12 roda duzentos ciclos até o solo saturar em 100%, porque é ali que
um teste de cruzamento ingênuo vira condição permanente e o alerta viraria spam.

O **T13 guarda a fronteira entre escassez e colapso**. Ele compara a captação
média do dia com o consumo de manutenção dos quatro talhões, e falha se a
calibragem cair para o lado errado. Sem ele, mudar `consumoPorBombaPorTick` ou
`recargaSolarPico` pode devolver o sistema ao estado em que nenhum talhão sai do
crítico depois do primeiro bloqueio, e nada nos outros testes acusaria.

Os testes de bloc cobrem o que a interface promete: telemetria recebida vira
estado carregado, a perda de contato não apaga a última leitura conhecida, a
leitura seguinte reconecta a tela sozinha, a recusa do servidor chega à
interface com a mensagem original, a notificação de bloqueio dispara só na
virada para bloqueado, e previsão e produção indisponíveis viram estado
discreto em vez de tela quebrada.

## Balanço hídrico

A fazenda opera no limite, e de propósito. A captação solar cobre a manutenção
dos talhões por pouco, mas não cobre irrigação plena simultânea, e é essa margem
estreita que faz o sistema ter os dois comportamentos que o caderno pede: ele
chega ao bloqueio de emergência e também se recupera dele.

### Os números, medidos

Cada talhão precisa de bomba durante 28,6% do tempo para se manter na faixa
segura, porque a umidade sobe 3,0 por ciclo irrigando e cai 1,2 por ciclo sem
irrigação, então `1,2 / (3,0 + 1,2)`. Com quatro talhões, isso dá 1,14 bombas
ligadas em média, de forma contínua.

| | Cálculo | Pontos percentuais por dia |
| --- | --- | --- |
| Captação solar | `1,50 x média do seno x 48 ciclos de sol` | **45,8** |
| Consumo de manutenção | `1,14 bombas x 0,40 x 96 ciclos` | **43,9** |
| Saldo | | **+2,0** |

A folga é de 4%. No pico do dia, porém, quatro bombas ligadas consomem 1,60
contra os 1,50 da captação, então **irrigação plena simultânea derruba o
reservatório mesmo ao meio-dia**. O sistema é sustentável em regime e vulnerável
em pico, que é exatamente o que torna o bloqueio uma proteção necessária em vez
de um detalhe decorativo.

### O cenário, observado em execução

O estado inicial coloca a fazenda em estiagem de madrugada: reservatório em 26%,
os quatro talhões abaixo ou rente ao gatilho, e o relógio às 3h, quando não há
sol nenhum para repor água. Medido em velocidade normal, a partir do reset:

| Tempo real | Hora na fazenda | O que acontece |
| --- | --- | --- |
| 0s | 03h | Reservatório 26%, talhões entre 20% e 26% |
| ~4s | 04h | As quatro bombas ligam sozinhas (RN04) |
| **15s** | 05h | **Bloqueio de emergência** aos 14,8% (RN06) |
| **53s** | 09h | **Liberação** aos 25,6%, pela captação solar (RN09, RN12) |
| daí em diante | | Reservatório entre 23% e 44%, talhões ciclando entre 20% e 47% |

Os três cenários da apresentação cabem em **53 segundos sem acelerar nada**, e
depois o sistema se mantém estável sozinho. O bloqueio acontece de madrugada,
quando a captação é zero, e quem traz a fazenda de volta é o amanhecer.

### Dimensionamento

Uma fazenda real não é calibrada assim por acaso. Dimensionar reservatório e
captação para a demanda de um pomar é decisão de projeto agronômico, não de
software: envolve área irrigada, cultura, evapotranspiração local e orçamento de
painel solar. O que o sistema de automação faz diante do dimensionamento que
recebeu é irrigar enquanto há água, travar tudo quando não há, e voltar a operar
quando a fonte se recupera.

### Irrigação sem priorização

O sistema trata todos os talhões com igualdade, então quando o bloqueio é
liberado todos os que estiverem abaixo do gatilho são irrigados ao mesmo tempo,
o que é justamente o pico de consumo que o reservatório não sustenta. Uma regra
de priorização por criticidade, irrigando apenas o talhão mais seco abaixo de um
patamar de conforto, suavizaria essa queda e entraria como mais uma função no
mesmo módulo de regras, sem tocar em transporte nem em interface.

Vale registrar o que foi medido a respeito: a priorização **não** substitui o
dimensionamento. Numa calibragem em que a captação fica abaixo da manutenção,
simular uma bomba por vez não tira os talhões do crítico, porque enquanto um
sobe 3,0 os outros três caem 1,2 cada. A priorização melhora o pico; quem
resolve o regime é o balanço da tabela acima.

### Pausa noturna da captação

À noite a captação solar é zero e o reservatório fica parado até o amanhecer
simulado. Não é defeito, é o comportamento esperado de um sistema movido a sol,
e o painel diz isso com todas as letras. Se a demonstração cair num horário
simulado ruim, o botão de reiniciar cenário devolve a fazenda para a manhã.

### Telemetria sem persistência, inspeções com banco

O estado da fazenda vive na memória do servidor e o histórico tem teto de 500
eventos, descartando os mais antigos. Reiniciar o servidor zera a simulação. É
uma decisão alinhada ao caderno do HackUFRA, que proíbe persistência local e não
exige banco de dados, e ela foi mantida.

As inspeções de talhão, que entraram no NAP 02, são o oposto: vão para o SQLite
em `servidor/dados/biosolar.db` e sobrevivem a qualquer reinício, junto com as
fotos gravadas em `servidor/dados/fotos/`. São duas naturezas diferentes de
dado. Telemetria é leitura instantânea de um modelo que roda em tempo real;
inspeção é registro de campo, feito por uma pessoa, que só tem valor se durar.

## Evolução futura

Em uma versão com pomar real, a camada de simulação daria lugar à leitura de
sensores de umidade de solo e boia de nível, e as bombas passariam a ser
acionadas por relé, sem que o motor de regras precisasse mudar, porque ele já
recebe estado e devolve decisão sem saber de onde o estado veio. Junto com isso
entrariam a priorização por criticidade descrita acima, o balanço energético
solar completo, indicando as janelas em que irrigar sai mais barato, e o
histórico de telemetria persistido para análise de safra, no mesmo banco que
hoje já guarda as inspeções de campo.
