# Orange Scout | Inventário de dados para os termos

Rascunho técnico do comportamento implementado, a revisar antes da publicação.

| Dados | Onde ficam | Finalidade |
| --- | --- | --- |
| Nome e escudo do time, nome e camisa do jogador, formação e estatísticas | SQLite e armazenamento privado do aparelho | Operação offline, continuidade da partida, histórico e relatórios |
| Localização da partida | Coordenadas no SQLite se houver autorização do sistema. Cidade no Supabase quando identificada | Identificar o município e abrir o local da partida em mapas |
| ID aleatório por partida, dia, formato, placar, cidade opcional e métricas por jogador por lado | API Spring Boot e Supabase, mediante ativação da opção de compartilhamento | Pesquisa futura e análise de desempenho e participação |
| Formato, placar, números das camisas e métricas da equipe | API Spring Boot e OpenAI, quando o usuário confirma a geração | Produzir a análise da equipe no idioma do aplicativo |
| Eventos de tela, nomes de eventos de uso e diagnósticos técnicos de falha | Firebase Analytics e Crashlytics, quando configurados e autorizados | Entender o uso e corrigir falhas |

As métricas incluem arremessos acertados e errados de um, dois e três pontos, roubos, perdas de bola, tocos, assistências, rebotes ofensivos e defensivos, faltas e segundos em quadra. O tempo é medido pelo registro ativo, com pausa manual e ao deixar o app em segundo plano. O elenco da partida inclui titulares e reservas, inclusive quem não entrou em quadra. Nomes, números de camisa, escudos, identificadores locais e coordenadas exatas ficam fora do payload de sincronização. Quando há coordenadas, o app as arredonda para duas casas decimais. O servidor pode encaminhar esse ponto aproximado ao geocodificador configurado e persiste apenas a cidade. A geocodificação do sistema operacional também pode usar serviços de rede da plataforma.

A sincronização para pesquisa e os diagnósticos têm opções independentes e inicialmente desligadas. Uma vez permitida, a sincronização tenta enviar partidas concluídas na abertura do app, em segundo plano. Falhas de rede mantêm a fila local. Desativar o compartilhamento impede novos lotes e não apaga os registros já enviados. Excluir uma partida do histórico apaga sua cópia local. O Firebase pode coletar identificadores técnicos, informações do dispositivo e relatórios de falha conforme a configuração do projeto. A aplicação omite parâmetros legados que podiam carregar nomes, IDs, coordenadas ou mensagens de erro.

O relatório de equipe é solicitado separadamente. A requisição à OpenAI usa `store: false`. O payload do relatório omite nomes, escudos, coordenadas e identificadores locais. O PDF é montado no aparelho e pode incluir o nome do time e a data, obtidos do histórico local. O usuário decide onde salvar ou compartilhar o arquivo.

Antes de publicar os termos, definir responsáveis e canal de contato, prazo de retenção, regiões dos serviços configurados, rotina de exclusão de dados enviados e como os participantes das partidas serão informados sobre o registro das métricas.
