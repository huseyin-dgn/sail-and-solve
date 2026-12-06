FROM dart:3.14.0-sdk AS build
WORKDIR /app
COPY apps/game_server/docker-workspace.yaml pubspec.yaml
COPY pubspec.lock pubspec.lock
COPY packages/game_core/pubspec.yaml packages/game_core/pubspec.yaml
COPY packages/backend_contracts/pubspec.yaml packages/backend_contracts/pubspec.yaml
COPY packages/game_content/pubspec.yaml packages/game_content/pubspec.yaml
COPY apps/game_server/pubspec.yaml apps/game_server/pubspec.yaml
COPY packages/game_core/lib packages/game_core/lib
COPY packages/backend_contracts/lib packages/backend_contracts/lib
COPY packages/game_content/lib packages/game_content/lib
COPY apps/game_server/lib apps/game_server/lib
COPY apps/game_server/bin apps/game_server/bin
RUN dart pub get && dart compile exe apps/game_server/bin/server.dart -o /app/game_server

FROM scratch
COPY --from=build /runtime/ /
COPY --from=build /app/game_server /app/game_server
USER 65532:65532
ENV HOST=0.0.0.0 PORT=8080
EXPOSE 8080
ENTRYPOINT ["/app/game_server"]
