# Orange Scout

Aplicativo Android offline para registro de partidas de basquete. O Flutter grava times, jogadores, partidas e estatísticas no SQLite. O servidor Java com Spring Boot só recebe lotes de partidas concluídas para pesquisa e análise no Supabase.

## Android

Use Flutter 3.44, JDK 17 e o Android SDK. Na raiz do projeto:

```sh
flutter pub get
flutter run
flutter test
flutter build apk --debug
```

O app abre sem cadastro e funciona sem servidor. Comece cadastrando dois times com os jogadores. Os formatos 1 × 1, 3 × 3 e 5 × 5 definem a quantidade em quadra. O histórico e o preço para relatórios usam o elenco real registrado no início da partida. O menu de jogo permite pausar a contagem de tempo, substituir jogadores e terminar a partida. Os relatórios oferecem uma prévia de preço sem cobrança.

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

## Firebase opcional

Registre o app Android `com.example.orangescoutfe` no Firebase com Analytics habilitado. Salve `google-services.json` em `android/app/` e compile com `--dart-define=ENABLE_FIREBASE=true`. Com esse arquivo, o build aplica os plugins Google Services e Crashlytics. A opção **Compartilhar diagnósticos de uso** controla a coleta. Consulte [os dados tratados](docs/dados-e-privacidade.md) ao preparar os termos.

## Autoria

Iago José Ramos de Carvalho.
