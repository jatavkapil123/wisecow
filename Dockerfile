FROM ubuntu:24.04

WORKDIR /app

RUN apt-get update && apt-get install -y \
    bash \
    cowsay \
    fortune-mod \
    fortunes-min \
    netcat-openbsd \
    && rm -rf /var/lib/apt/lists/*

ENV PATH="/usr/games:${PATH}"

COPY . .

RUN chmod +x *.sh

EXPOSE 4499

CMD ["bash", "wisecow.sh"]