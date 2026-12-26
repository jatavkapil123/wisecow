FROM ubuntu:24.04

WORKDIR /app
ENV PATH="/usr/games:${PATH}"

COPY . .

RUN apt-get update \
    && apt-get install -y --no-install-recommends cowsay fortune-mod netcat-openbsd \
    && sed -i 's/\r$//' wisecow.sh \
    && chmod +x *.sh \
    && rm -rf /var/lib/apt/lists/*

EXPOSE 4499
CMD ["bash", "wisecow.sh"]