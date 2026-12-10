# Imagem do servidor para hospedagem, usada pelo Render.
#
# O contexto do build e a raiz do repositorio, e nao a pasta servidor, porque
# o servidor depende do pacote compartilhado por caminho relativo. Compilar de
# dentro de servidor/ deixaria o compartilhado de fora e o pub get quebraria.

FROM dart:stable AS compilacao

WORKDIR /origem

# Os dois pacotes, nessa ordem, para o caminho relativo do pubspec bater.
COPY compartilhado/ compartilhado/
COPY servidor/ servidor/

WORKDIR /origem/servidor
RUN dart pub get

# `dart build cli` e nao `dart compile exe`: o pacote sqlite3 usa build hooks,
# que o compile nao suporta. O build gera <saida>/bundle/ com o executavel em
# bin/ e as bibliotecas nativas em lib/, e o executavel procura essas
# bibliotecas por caminho relativo a ele. Por isso o bundle e copiado inteiro,
# com a estrutura preservada.
RUN dart build cli --output /origem/saida

FROM debian:stable-slim

# Nao instala libsqlite3: o proprio bundle traz a biblioteca, conferido com
# `dart build cli` local, que copiou libsqlite3 para bundle/lib/. Os
# certificados sao para as chamadas https a Open-Meteo e ao SIDRA.
RUN apt-get update \
    && apt-get install --no-install-recommends --yes ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY --from=compilacao /origem/saida/bundle/ /app/bundle/

# O banco e as fotos nascem aqui, relativos ao diretorio de trabalho. Em plano
# gratuito o disco e efemero, entao isto se perde a cada reinicio e o servidor
# semeia o banco de novo.
RUN mkdir -p /app/dados

# A hospedagem informa a porta real pela variavel PORT.
ENV PORT=8080
EXPOSE 8080

CMD ["/app/bundle/bin/servidor"]
