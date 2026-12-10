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
RUN dart compile exe bin/servidor.dart -o /origem/servidor/bin/servidor

# Imagem final enxuta. Nao e `scratch` porque o pacote sqlite3 carrega a
# biblioteca libsqlite3 do sistema em tempo de execucao.
FROM debian:stable-slim

RUN apt-get update \
    && apt-get install --no-install-recommends --yes libsqlite3-0 ca-certificates \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY --from=compilacao /origem/servidor/bin/servidor /app/servidor

# O banco e as fotos nascem aqui. Em plano gratuito o disco e efemero, entao
# isto se perde a cada reinicio e o servidor semeia o banco de novo.
RUN mkdir -p /app/dados

# A hospedagem informa a porta real pela variavel PORT.
ENV PORT=8080
EXPOSE 8080

CMD ["/app/servidor"]
