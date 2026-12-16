# Instalação privada no Windows por USB

O IPA gerado pelo GitHub Actions é **sem assinatura**. Não é um app da App Store, não é um binário modificado do X e precisa de assinatura Apple válida. O identificador fixo é `social.espelunca.twitter`; não use o identificador do X oficial. Não é necessário apagar o X. A sessão web é independente.

1. Abra https://github.com/lucascasanho/Twitter/actions e escolha iOS Build. Execute Run workflow na branch development se necessário. Somente use um run verde correspondente ao commit desejado.
2. Baixe o artefato Twitter-unsigned-iPhone e extraia o ZIP. Confira o SHA-256 do IPA com `Get-FileHash .\Twitter-unsigned.ipa -Algorithm SHA256` no PowerShell.
3. O Dispositivos Apple para Windows permite reconhecer, sincronizar e copiar arquivos, mas não assina nem instala IPAs arbitrários. Não copie o IPA para a aba Arquivos esperando instalar.
4. Para instalar por USB, use uma ferramenta de assinatura pessoal como https://sideloadly.io/ (terceiro, não é loja). Siga os pré-requisitos do fornecedor: versões desktop de iTunes/iCloud obtidas da Apple, não as versões Microsoft Store, se exigidas. Não instale drivers conflitantes. Não compartilhe a senha Apple com este projeto nem coloque credenciais no GitHub.
5. Conecte o iPhone desbloqueado, confirme Confiar neste computador, abra Sideloadly, selecione o aparelho, carregue o IPA e use o modo Apple ID Sideload. Confira que o identificador final é distinto do X e permaneça com o mesmo identificador e Apple ID em futuras atualizações. Clique Start e siga as solicitações locais de autenticação.
6. No iPhone, se solicitado, habilite Ajustes > Privacidade e Segurança > Modo de Desenvolvedor, reinicie e confirme. Se solicitado, confie no perfil em Ajustes > Geral > VPN e Gerenciamento de Dispositivo.
7. Abra Twitter, autentique-se exclusivamente no site x.com e valide o checklist abaixo. Em conta Apple gratuita, normalmente é preciso renovar a assinatura em sete dias; o fornecedor oferece renovação automática quando configurada. A alternativa oficial é Xcode/Apple Configurator em macOS com provisioning apropriado.

## Atualizações e rollback

### Versão 0.9.2 · build 16

1. Use **Twitter-0.9.2-16-unsigned.ipa** para assinar a instalação que inclui o widget. Confira **Configurações → Sobre** e a revisão correspondente do Actions.
2. Feche e reabra pelo ícone. Confira que a timeline começa a carregar sem gesto. Na tela inicial, use **Novo Tweet → Escrever**, digite, vá à tela inicial e volte pelo widget. Confira se o texto e os comandos permanecem visíveis. Cancele e escolha **Manter**.
3. Digite no compositor do site com o teclado aberto. Abra **Revisar com Grok** no topo, teste Revisar ou Encurtar com um rascunho de teste e aplique a sugestão. Abra o menu lateral e compare as duas contagens com o próprio perfil.

### Versão 0.9.1 · build 15

Use Twitter-0.9.1-15-unsigned.ipa para instalar com as duas extensões e confira **Configurações → Sobre**, versão 0.9.1, build 15 e prefixo do commit do Actions. Abra um tweet novo, digite uma frase e confira **Revisar com Grok** com o teclado aberto e fechado. Repita a partir do widget, no editor após **Continuar → Inserir texto**. Se houver geração de imagem, verifique a ação do site e o retorno à revisão ao fechar o menu. Use um rascunho de teste para verificar Revisar, Encurtar, aplicar e desfazer.

### Versão 0.9.0 · build 14

1. Guarde o IPA anterior e os rascunhos. No commit exato do Actions, execute `python ios/verify_ipa.py caminho-do-artefato.zip SHA256-DO-ZIP`. Use o hash do artefato do Actions. Compare o hash do IPA antes da assinatura com o arquivo .ipa.sha256. Selecione **Twitter-0.9.0-14-unsigned.ipa**. A variante basic exclui o widget e o compartilhamento. Verifique se a ferramenta manteve e assinou TwitterWidget e TwitterShare com os perfis corretos, sem alterar a identidade do app. Renove os três perfis juntos.
2. Confira **Configurações → Sobre**, 0.9.0 (14) e os primeiros 12 caracteres da revisão. Volte à tela inicial e toque em **Escrever** com o app encerrado, em segundo plano, aberto na timeline e sobre um perfil. Repita com texto no editor. Confira uma janela, foco, teclado, conteúdo mantido, cancelamento e retorno. Teste também o widget pequeno, médio e o controle de iOS 18+. Se voltar à tela inicial antes de editar, anote a hora e confira em Ajustes → Privacidade e Segurança → Análise e Melhorias → Dados de Análise se há relatório do processo Twitter ou JetsamEvent correspondente. Confira o bundle e a versão. Não envie dados pessoais ou da sessão.
3. Experimente textos longos, edição no meio, ditado, emojis, teclado externo e de terceiros, fonte ampliada, duas orientações e temas. Confira cabeçalho, cursor e comandos em respostas, citações, thread, enquete e mídia. Mova o Grok para o submenu. Teste cancelar, imagem, revisar e encurtar em português, resposta real, aplicar, desfazer e conflito. Use texto sem dados pessoais. Confira negação de acesso e falha de conexão.
4. Não publique na conta pessoal. Em conta de teste autorizada, confira texto e anexo no site após **Continuar → Inserir**. Só então toque em **Tweetar**. Verifique o link real da confirmação, o fechamento do editor do widget e a permanência no app. Repita com sessão expirada, offline, erro e retorno ao rascunho. Confira a publicação convencional separadamente. Não repita um envio incerto.
5. Em **Seguindo → Recente**, observe a chegada de 1, 10, 50 e 100 tweets acima da leitura, com o cabeçalho aberto e recolhido. Confirme o mesmo ID e posição após tocar no contador do leitor e no aviso do site. Teste o comando intencional de ir ao topo, reabertura, lacunas, paginação e mídias. Se o site restaurar outra aba ou ordem, registre a limitação.
6. Confira o menu em duas contas, compare com o próprio perfil, abra as duas listas, volte, siga ou deixe de seguir apenas em ambiente de teste e confira as atualizações. Verifique a ausência de banner, espaço e separador promocional. Repita o checklist anterior para anúncios, downloads, login oficial, segundo fator, notificações, atalhos, Siri, compartilhamento, navegação e uso prolongado. Não adicione perfis de outras equipes para tentar ativar passkeys.
7. Para voltar, use o IPA preservado 0.8.1 (13), com os mesmos identificadores e equipe de assinatura. Se o instalador recusar uma versão inferior, gere a revisão anterior com build superior. Não apague dados para tentar rebaixar. A restauração do código parte de `6dd5c1d`.

### Versão 0.8.1 · build 13

1. Guarde o IPA instalável anterior. Na revisão exata do Actions, execute `python ios/verify_ipa.py caminho-do-artefato.zip SHA256-DO-ZIP`. Confira em dist os dois IPAs sem assinatura e os arquivos .sha256. O completo inclui widget e compartilhamento. Use o básico somente se precisar remover as extensões antes da assinatura. Siga o procedimento USB acima preservando equipe e identificadores.
2. Em **Configurações → Sobre**, confira versão 0.8.1 e build 13 seguido dos 12 primeiros caracteres do commit. A geração local sem GITHUB_SHA mostra “local”. Se a revisão não coincidir, interrompa o teste e identifique o pacote instalado.
3. Grave o lançamento a frio, login, rede lenta e offline, troca de tema, abas, recriação do cabeçalho, retorno da suspensão e recarga sem cache. Examine quadro a quadro as áreas de marca, o botão de fechar, o Grok e o texto dos tweets. Use uma sessão descartável para testar limpeza de dados. Não grave credenciais.
4. Confira a aba e a ordem restauradas pelo site antes de interagir. Se Para você ou Popular abrir, registre que a seleção inicial falhou. Teste em Seguindo → Recente com duas contas de teste autorizadas e relógios sincronizados. Registre horário de publicação e de montagem, o ID e a posição de C antes e depois de cada lote. Confira a sequência C, B, A, D, E, F ao subir e a ausência de salto ao dispensar o indicador. Repita o roteiro da 0.8.0, incluindo mídia, pausa prolongada e navegação. Não publique em conta pessoal.
5. Para retornar, reinstale o pacote anterior com a mesma identidade e equipe. O ponto de restauração do código é a1464a4. Não apague o app antes de preservar dados e mídias.

### Versão 0.8.0 · build 12

Use o procedimento da 0.7.0, com os três identificadores se for usar widgets e compartilhamento. O verificador atual confere os dois arquivos sem assinatura, versão 0.8.0, build 12. O IPA completo e o básico usam a mesma identidade. Guarde uma cópia da versão anterior e das mídias salvas. Evite desinstalar primeiro. O projeto não fornece perfis, APNs ou chaves de assinatura.

**Roteiro no aparelho**

1. Selecione Seguindo e Recente pelo site. Confira que o menu só abre ao toque. Em claro e escuro, verifique a logo no centro em relação à tela. Alterne direção, desacelere, teste Reduzir Movimento e volte ao topo. Verifique avatar, abas, adicionar timeline, transmissões, botão flutuante, áreas seguras e barra inferior.
2. Marque uma linha de um tweet intermediário. Espere novos tweets em Wi-Fi, toque no contador, suba manualmente, confira tempos, Retweets e IDs. Compare a linha após mídia tardia, atualização manual, aba, conversa, perfil, pesquisa, logout, mudança de conta, background e reabertura. Repita após horas sem uso e desconexão. Confira lacunas e o retorno quando o original desaparecer. Observe anúncios e células vazias. Não provoque limites de rede.
3. Baixe uma mídia permitida sem reproduzir, teste duas simultâneas e uma terceira na fila. Compare MP4, GIF e HLS, se disponíveis. Confira seleção, resolução, duração completa, sincronização de áudio e loop. Saia do tweet, minimize, bloqueie, cancele e tente novamente. Teste Fotos com permissão e recusa, Arquivos local e compartilhamento. Abra os arquivos salvos fora do app. Remova itens da fila após salvar.
4. Com consentimento, teste eventos novos de cada tipo, repetições, tipos desativados, prévias ligadas e desligadas, Foco, som, badge, agrupamento e abertura de perfil, conversa e tweet. Teste sessão expirada, conta diferente e logout. Compare primeiro plano, suspensão, bloqueio e encerramento. Uma contagem recebida em segundo plano não tem o texto da interação.
5. Repita os passos 4–7 da 0.7.0 e compare abertura, transições, dados, bateria e memória com Instruments. Confirme que as permissões de cada extensão são válidas. Os testes de desktop e a compilação no Actions não cobrem esse roteiro.

Para rollback, use o IPA anterior assinado com a mesma equipe ou reverta os commits da entrega após beba03a em ordem inversa em development. Incremente o build em todos os targets e ajuste o verificador antes de redistribuir. Nunca force a referência remota.

### Versão 0.7.0 · build 11

1. Guarde o IPA anterior. Escolha o pacote completo para testar extensões. Confira os três executáveis e os hashes com `python ios/verify_ipa.py caminho-do-artefato.zip SHA256-DO-ZIP`. Use o digest do artefato no GitHub. Os arquivos de saída ficam em dist. O script também cria um IPA básico local, sem PlugIns, antes de assinar.
2. Mantenha o identificador do app. Cada extensão precisa de assinatura e perfil próprios válidos para a equipe, com sufixos .widget e .share. O [Sideloadly](https://sideloadly.io/) oferece remoção de extensões. Confira que nenhuma foi removida ao testar o pacote completo. Se não puder assinar ou instalar as três partes, use a variante basic. Ela mantém o editor e os Atalhos no executável principal. Não altere main nem publique o IPA de marca.
3. Uma [Personal Team](https://developer.apple.com/help/account/basics/about-your-developer-account/) tem limites de registros e de validade. Conte até três identificadores para o pacote completo. Não há App Groups, Keychain Sharing ou certificados no projeto. O app precisa estar instalado e aberto ao menos uma vez para verificar sessão e disponibilidade. Conceda somente permissões solicitadas pelo fluxo que você escolheu.
4. Após desbloquear, teste **Novo Tweet** na galeria de widgets pequena e média, a opção circular na tela bloqueada e o controle no iOS 18 ou posterior. No app Atalhos, use **Abrir compositor rápido**, **Continuar rascunho** ou **Preparar tweet para publicação**. Passe texto, URL convertida para texto ou resultado de Ditar Texto. Escolha uma ação. Para o botão de ação, associe o atalho nos Ajustes de um iPhone compatível. Teste a Siri. Alternativa de URL para abrir o editor sem conteúdo em um atalho: `espeluncatwitter://compose/write`.
5. No Safari e em Fotos, teste **Compartilhar → Twitter**. Confira a prévia, edite e use Copiar para Novo Tweet ou Salvar rascunho em Arquivos. A opção Colar do editor usa o formato do app. A transferência substitui a área de transferência local e expira em cinco minutos. O arquivo .tweetdraft só é removido por quem o salvou. Não inclua informações privadas em widgets ou frases de Siri.
6. Experimente uma foto, GIF, vídeo e link em separado. Confira conta, texto, anexos e limite no site. Valide sessão expirada, falha de rede e retorno sem repetir o envio. Não teste envio com conteúdo real sem intenção de publicá-lo. Em caso de dúvida, confira o perfil antes de tentar outra vez.
7. Compare perfis frios e já abertos, retorno com gesto, imagens em rede lenta, modo de pouca energia, memória e bateria em Instruments. Repita o roteiro 0.6.0. No tema claro e escuro teste Gerar imagem, Revisar, Encurtar, comparação, desfazer, respostas, threads, anexos e cancelamento. Use texto não sensível nas consultas ao Grok.

Para voltar à 0.6.0, reverta em development os commits posteriores à base f9dc42b desta entrega, do mais recente ao mais antigo. Use build superior para redistribuição. O arquivo de rascunho exportado não será aberto pela versão antiga.

### Versão 0.6.0 · build 10

Guarde o IPA assinado anterior e instale a atualização com a mesma identidade. Valide estes cenários em um iPhone com sessão própria.

1. Confira Seguindo e Recente em português e inglês após login, reativação e gesto de atualizar. Teste a seleção manual e o aviso se Popular persistir. Confira que o teclado, rascunho e login continuam intactos.
2. Pare no meio de um tweet e anote a primeira linha visível. Espere novas publicações, carregue fotos e GIFs, abra vídeo, conversa e perfil e volte. Compare a posição. Teste também depois de encerrar o app. Confira o contador e o caminho do mais antigo para o mais novo.
3. Depois de algumas horas, confira o aviso de lacuna, a presença do controle do site e o retorno à âncora. Não force rate limits. Procure duplicatas, espaços de anúncios e saltos em uso prolongado.
4. Teste Leitura local, modo avião, reabertura, reconexão, troca de conta, saída e limpeza. A cópia tem só texto e pode estar desatualizada. Sem conta identificada ou sem gravação anterior a cópia não estará disponível.
5. Repita notificações, áudio de outro app, vídeos por toque, GIFs, downloads, termos clássicos, menus, filtros e revisão das versões abaixo.

Para desativar o acompanhamento, desligue **Priorizar Seguindo → Recente**. Para voltar ao código anterior, reverta os commits desta entrega em development, começando pelo mais recente. A base é `40f301a`. Atribua build superior ao instalado para uma nova distribuição. Uma reinstalação pode perder a sessão e a leitura local.

### Versão 0.5.1 · build 9

Instale por cima da versão anterior com a mesma conta e o mesmo identificador no Sideloadly. Abra o compositor e digite “ola  mundo ,vc tambem?”. Toque em **Revisar texto** na barra acima do teclado. Confira a sugestão “Olá mundo, você também?”. Teste cancelar, restaurar e aplicar, inclusive em uma resposta ou uma sequência de tweets. A ferramenta de geração de imagens do site não faz parte desse fluxo.

Para usar a IA, toque em **Enviar ao Grok para revisar** somente se quiser compartilhar o rascunho. Confira se o pedido abriu no chat de texto, se houve apenas um envio e se a sugestão retornou à prévia. Entre na conta no site oficial se for necessário. Se o site estiver em modo de imagem, volte ao chat vazio antes de continuar. Confira menções, emojis e links antes de publicar.

### Versão 0.5.0 · build 8

Use o Sideloadly com o mesmo Apple ID e identificador da versão instalada. Assine o novo IPA e instale por cima da versão anterior.

1. Abra **Configurações → Notificações**. Se usava a versão anterior, confira se **Permitir notificações**, **Alertas do iPhone**, **Número no ícone** e **Verificar em segundo plano** estão ativos. Abra os Ajustes do iPhone e autorize Tela Bloqueada, Central de Notificações, Banners, Sons e Avisos. Teste com entrega imediata e sem Foco.
2. Toque em **Enviar alerta de teste**. Assim que o pedido for aceito, bloqueie a tela e aguarde pelo menos dez segundos. Antes de dispensar o alerta, volte ao app pelo ícone e confira o diagnóstico na mesma tela. Se não apareceu, anote o resultado e quais permissões estão desativadas. O teste é local e independe do X.
3. Acesse a página inicial com sessão ativa. Confira a hora da última sincronização e os contadores. A primeira leitura não gera alerta. Peça uma nova interação e compare o total do site com o número no app e no ícone. O iOS decide quando executar verificações em segundo plano. O Sideloadly com Apple ID gratuito não habilita push remoto via APNs.
4. No compositor, experimente **✦ Revisar**. Confira ortografia, emojis, links e menções. Para IA, toque em **Revisar com o Grok → Inserir pedido**, confira e envie no Grok. Selecione só a resposta e toque em **Usar seleção → Aplicar**. Se o site mudou, use copiar e colar. Confira o resultado antes de publicar.
5. Em um tweet com vídeo ou GIF, toque na seta, escolha a mídia e salve em Fotos ou Arquivos. Se não houver link, abra o tweet, inicie a reprodução e tente novamente. Para animações, teste também o MP4. Se a seta não aparecer na tela cheia do iOS, retorne ao player do tweet. Para relatar falhas, anote a mensagem do painel e se o player estava no feed, numa citação ou no tweet aberto. Não envie cookies nem links temporários do CDN.
6. Inicie música em outro app, abra o Twitter com um vídeo no primeiro tweet e role a página inicial. Confira que a música continua, que vídeos ficam parados e que GIFs funcionam sem som. Use **Abrir tweet** para dar play em um vídeo e volte ao início. Verifique se o vídeo parou e se a música continua.

### Versão 0.4.0 · build 7

Instale sobre a versão anterior com o mesmo identificador e assinatura. Confira o pássaro branco centralizado e siga estes testes.

1. Abra **Configurações → Notificações** no menu lateral ou com dois toques de dois dedos. Ative **Permitir notificações**. Se recusar, use **Abrir Ajustes do iPhone**, autorize e volte ao app para ativar.
2. Ative os alertas, selecione **Enviar alerta de teste** e vá à Tela de Início. Em cinco segundos, confira o alerta na Central de Notificações. O teste não altera a contagem. Confira também as opções de som, avisos no ícone, Foco e resumo agendado do iOS.
3. Compare **Última leitura do site** com as duas abas. Receba uma interação e uma mensagem. Confira o total, os avisos, o destino ao tocar em cada um e a redução após a leitura. Reabra o app e confirme que a mesma contagem não gera outro alerta.
4. Desative uma categoria e depois o número no ícone. Verifique o total após cada mudança. Ao desativar as notificações ou sair da conta e chegar à tela de login, confira a limpeza dos avisos e do contador.
5. Opcionalmente, ative **Verificar em segundo plano** e permita a atualização em segundo plano nos Ajustes. Deixe o app em segundo plano sem forçar o encerramento. O iOS decide quando conceder tempo de execução. O teste agendado comprova a entrega local, sem validar atualizações do site em segundo plano.

Edite somente a branch development. A versão de marketing está em ios/project.yml. Incremente versão/build em cada release, mantenha o bundle ID e o Apple ID de assinatura. Baixe o IPA do run verde e instale sobre o Twitter pessoal, nunca sobre o X. Guarde o ZIP de uma versão funcional, pois o artefato expira. Reinstalar uma versão anterior pode não preservar dados; faça backup conforme aplicável.

## Checklist manual

- Instalação lado a lado com X; ambos abrem; ícone e nome corretos.
- Login, 2FA, sessão após reiniciar, mídia, teclado, links, tweets e retweets.
- Seguindo na abertura fria e retorno à tela inicial; seleção manual respeitada; não interromper composer.
- Filtros de promovidos, recomendações, Premium e termos clássicos ligados/desligados; posts orgânicos e discussões sobre Premium intactos.
- Tema claro/escuro, erros de rede, iOS 16+ e iPhone real.

Não foi validado em iPhone. Filtros de DOM são heurísticos, não bloqueiam anúncios na rede nem garantem cobertura; não desbloqueiam Premium. Login/WebKit e políticas do X podem mudar. Notificações push nativas do X não estão implementadas.

Referências: https://developer.apple.com/help/account/basics/about-your-developer-account/ ; https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device/ ; https://support.apple.com/guide/devices-windows/transfer-files-between-your-devices-mchl4bd77d3a/windows ; https://sideloadly.io/faq

## Versão 0.2.1

Atualização sobre o app instalado usando a mesma conta de assinatura e bundle ID; não apagar o X. Testar anúncios marcados em PT/EN, tweets orgânicos, rolagem sem abrir vídeos, reprodução por toque e Seguindo. As fixtures não representam o DOM real autenticado.

## 0.2.2

Atualize mantendo a mesma conta de assinatura e bundle ID. Se um anúncio persistir, sem rolar a timeline abra Configurações → Diagnóstico de anúncios → Verificar filtro agora; registre as contagens e uma captura do anúncio (oculte dados pessoais). Nenhum relatório é transmitido automaticamente.

## Versão 0.3.0

Use a mesma conta e o mesmo identificador usado para assinar a instalação anterior. A barra nativa foi removida. Puxe para atualizar, abra o menu lateral ou toque duas vezes com dois dedos para acessar as configurações. Após mudar um filtro, atualize a página para repor entradas já removidas.

No iPhone, verifique estes casos após instalar.

- Alterne entre Para você e Seguindo. Role nos dois sentidos, abra respostas, busca, Explorar e perfis. Observe anúncios, espaços vazios e preservação de recomendações orgânicas com a opção de recomendações desligada.
- Confira os controles em português e inglês, o VoiceOver, o menu lateral sem Ads, configurações essenciais e o compositor sem alteração do texto digitado.
- Valide login, 2FA, reabertura, notificações do site, DMs, envio de mídia, respostas, curtidas, citações e retweets. Compare com a mesma conta no site. Não há push nativo nesta base.
- Abra vídeo e GIF com um toque. No player do site ou no menu do tweet, escolha **Baixar mídia**. Teste também pressionar a mídia, cancelar uma transferência, recusar a permissão de Fotos e salvar em Arquivos. No player de tela cheia do próprio iOS, volte ao player do site para baixar.
- Confira duração, áudio, resolução e animação em loop depois de salvar e compartilhar. Para relatar falhas, inclua versão do iOS, origem do feed e contagens do diagnóstico. Oculte dados pessoais e não envie cookies nem URLs de mídia.
