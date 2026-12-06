# Orange Scout

Aplicativo Android offline para registro de partidas de basquete. O Flutter grava times, jogadores, partidas e estatísticas no SQLite. O servidor Java com Spring Boot recebe lotes de partidas concluídas para pesquisa no Supabase e gera relatórios de equipe sob demanda.

## Android

Use Flutter 3.44, JDK 17 e o Android SDK. Na raiz do projeto:

```sh
flutter pub get
flutter run
flutter test
flutter build apk --debug
```

O app abre sem cadastro e funciona sem servidor. Comece cadastrando dois times com os jogadores. Os formatos 1 × 1, 3 × 3 e 5 × 5 definem a quantidade em quadra. O histórico e o preço para relatórios usam o elenco real registrado no início da partida. O menu de jogo permite pausar a contagem de tempo, substituir jogadores e terminar a partida. A permissão de localização é solicitada antes da partida. A captura acontece no início, e o jogo continua se a permissão for negada. O relatório de jogador mantém a prévia de preço.

Para habilitar a integração, compile com `--dart-define=SYNC_API_URL=https://seu-servidor`. O endereço deve ser HTTPS e apontar para a raiz da API. Em **Dados e privacidade**, o jogador pode permitir o compartilhamento de estatísticas. Na abertura, se houver pendências e a opção estiver ativa, o app envia diretamente o lote com timeout, sem aguardar a rede para exibir a interface. Cada confirmação marca as partidas daquele lote como sincronizadas no SQLite.

## API Spring Boot

1. Aplique [a migração](api/supabase/001_scout_matches.sql) no editor SQL do Supabase.
2. Configure `SUPABASE_URL` e `SUPABASE_SECRET_KEY` no ambiente do servidor. Use uma chave secreta do Supabase. O APK só recebe a URL da API.
3. Opcionalmente configure `GEOCODER_URL` com o endpoint de geocodificação reversa compatível com Nominatim, e `GEOCODER_USER_AGENT` com a identificação do serviço. O endpoint é consultado quando o dispositivo tem coordenadas aproximadas e ainda não conseguiu resolver a cidade. O serviço deve permitir a taxa de consultas do aplicativo.
4. Execute a partir de `api/` com JDK 17:

```sh
./gradlew test bootJar
java -jar build/libs/orange-scout-sync-1.0.0.jar
```

`GET /health` verifica se o processo está no ar. `POST /v1/matches` valida e aceita até dez partidas por lote. O ID aleatório de cada partida é chave primária no Supabase. Reenvios são aceitos sem duplicar a linha. O endpoint de ingestão é público e limitado por endereço na instância. Para publicação, configure também limitação no proxy e trate essa fonte como dados submetidos por clientes ainda sem atestação. Sem credenciais do Supabase, o serviço responde 503 ao envio e o app tenta de novo na próxima abertura.

## Relatórios de equipe

- Configure `OPENAI_API_KEY` no servidor. `OPENAI_REPORT_MODEL` pode substituir o modelo padrão `gpt-4.1-mini`. A API usa a Responses API com uma saída JSON estruturada.
- Compile o app com `--dart-define=REPORT_API_URL=https://seu-servidor` se o relatório estiver em um endereço separado. Por padrão, o app usa a mesma URL HTTPS de `SYNC_API_URL`.
- Em uma partida concluída, abra **Estatísticas do time → Relatório do time**. Confirme o envio para gerar a análise e use **Exportar PDF** para salvar ou compartilhar.
- `GET /v1/reports/team` verifica a disponibilidade. `POST /v1/reports/team` recebe `locale` (`en` ou `pt-BR`), `mode`, `teamScore`, `opponentScore` e a lista `players`, com `jersey` e o objeto `stats` das 14 métricas. Retorna `summary`, `strengths`, `improvements`, `playerHighlights` e `nextSteps`.
- O endpoint limita chamadas a 10 por endereço por dia e a `REPORT_DAILY_LIMIT` por instância por dia (60 por padrão, em UTC). Os contadores reiniciam junto com o processo. Antes de expor o endpoint de geração publicamente, aplique controle de acesso e quota persistente no gateway para proteger o orçamento da API. O fluxo atual não cobra no aplicativo.

## Firebase opcional

Registre o app Android `com.example.orangescoutfe` no Firebase com Analytics habilitado. Salve `google-services.json` em `android/app/` e compile com `--dart-define=ENABLE_FIREBASE=true`. Com esse arquivo, o build aplica os plugins Google Services e Crashlytics. A opção **Compartilhar diagnósticos de uso** controla a coleta. Consulte [os dados tratados](docs/dados-e-privacidade.md) ao preparar os termos.

## Autoria

Iago José Ramos de Carvalho.
