# Histórico de versões

## 0.9.2 · build 16

- Inicia a timeline na montagem da cena e vincula a proteção visual do editor rápido ao ciclo de vida da janela.
- Mantém a revisão acima do compositor web, independentemente do menu do site, e reconhece campos associados ao controle de publicação.
- Usa as contagens da conta ativa já recebidas ou carrega sua página oficial de perfil ao abrir o menu.

## 0.9.1 · build 15

- Restaura o acesso à revisão de texto quando o compositor web só oferece geração de imagem ou recria a barra.
- Devolve o toque de geração de imagem ao controle do site e sincroniza o botão de revisão após navegação.

## 0.9.0 · build 14

- Rota de composição por cena, preservação da origem e do editor aberto, foco nativo e encerramento do fluxo do widget condicionado ao retorno do site.
- Layout do teclado com área de edição redimensionável e proteção da seleção.
- Revisão contextual no compositor e no submenu, com prioridade para a ação original e verificação de edições concorrentes.
- Interceptação antecipada do aviso de novos tweets, mantendo independentes o carregamento incremental e o comando intencional de ir ao topo.
- Contagens por conta e filtros reversíveis para promoções de instalação no menu.
- Testes de rotas em simulador, novos cenários WebKit e inspeção do pacote, da extensão e dos App Intents. Login preservado. Restrições de passkeys documentadas.

## 0.8.1 · build 13

- Integração das respostas recentes da página e do leitor auxiliar com inserção por ID, preservação da âncora e controle de lacunas por lote.
- Reconhecimento de navegação móvel e reagendamento após reconexão, com limites por rede e servidor.
- Substituição preventiva de marcas reconhecidas pelo vetor transparente #1DA1F2 desde o início do documento.
- Identificação da revisão em Sobre, verificação dos scripts empacotados e testes da ponte entre mundos do WebKit.

## 0.8.0 · build 12

- Cabeçalho recolhível, vetor azul de 24 pontos e navegação inferior preservada. Retirados cliques automáticos na aba, submenu e botões de novidades.
- Busca adaptativa pela página inicial oficial com validação de conta, lote incremental de texto, âncora com vizinhos e contador dispensável.
- Fila de duas transferências, escolha de variantes conhecidas, verificação de vídeo e GIF e confirmação de destino. A folha pode ser fechada sem cancelar.
- Alertas locais por interação reconhecida com deduplicação, categorias, preferência por tipo e prévias opcionais.
- Família iPhone explícita nas duas extensões. Verificador exige também a descrição da permissão de adição ao Fotos.

## 0.7.0 · build 11

- Prévia curta de perfil, pré-carregamento seletivo de miniaturas, redução de varreduras após mudanças de métricas, expiração de leitura e prévia do cache após identificar a conta.
- Menu do Grok em ferramentas reconhecidas, revisão e encurtamento explícitos, comparação Unicode com percentual local, aplicação condicionada e desfazer.
- Editor rápido nativo com ditado do teclado, mídia, rascunhos portáteis e confirmação pelo site. App Intents, App Shortcuts, links, widgets, controle e extensão de compartilhamento. Nenhum servidor ou credencial compartilhada.
- Ferramenta de validação do IPA completo e criação de uma variante sem extensões.

## 0.6.0 · build 10

- Seleção de Seguindo e Recente, aviso de ordem incerta e atualização incremental pelos controles da home.
- Ordenação limitada a blocos recentes reconhecidos. Deduplicação de eventos e células. Ancoragem por ID e distância na tela, indicador de novos tweets e detecção de possíveis lacunas.
- Leitura local de texto por conta e restauração de posição usando WebKit e Swift. Consulte os limites e testes em ios/README.md.

## 0.5.1 · build 9

- O botão nativo **Revisar texto** exibe um rascunho corrigido assim que o usuário o solicita. O texto original continua no compositor até a confirmação.
- O envio ao Grok é uma ação separada. A integração busca um chat vazio, ignora controles reconhecidos de imagem e identifica cada resposta por marcadores do pedido. O texto pode ser conferido e editado antes de aplicar.

## 0.5.0 · build 8

- Bloqueio de vídeo e áudio no início antes da primeira reprodução, com exceção dos GIFs silenciosos. A sessão de áudio permite que a música de outros apps continue.

- Botão de revisão do compositor, ortografia em português e acesso ao Grok da conta sem envio automático.
- Número de avisos no app e no ícone, indicadores de permissão do iPhone, teste de dez segundos e leitura alternativa dos indicadores da página inicial.
- Download em players que carregam depois do toque, associação de recursos por identificador da mídia, alternativa em MP4 para animações e mensagens de erro mais específicas. Redirecionamentos são aceitos somente dentro dos dois hosts HTTPS de mídia já permitidos.

## 0.4.0 · build 7

- Alertas locais de atividade e mensagens, som opcional e número de não lidas no ícone. O toque abre a respectiva aba do site.
- Configuração de permissões, alerta de teste e consulta opcional em segundo plano, sujeita à disponibilidade do iOS e do WebKit.
- Ícone centralizado de 1024 × 1024 e testes de leitura e reconciliação das contagens. A entrega com sessão autenticada requer validação em aparelho.

## 0.3.0 · build 6

- Os filtros passam a retirar entradas comerciais e intervalos de vídeo reconhecidos dos dados recebidos pelo site. A etapa visual trata rótulos, células recicladas, atalhos Ads e ofertas Premium.
- Termos clássicos em português e inglês para ações, contadores, avisos e acessibilidade. As preferências, o tema e o diagnóstico local continuam disponíveis.
- Remoção da barra superior nativa. Atualização por gesto e acesso às configurações pelo menu lateral ou dois toques de dois dedos.
- Download com confirmação, progresso, cancelamento e saída para Fotos, Arquivos ou compartilhamento. MP4 direto, HLS fMP4 compatível, GIF original ou conversão local com AVFoundation e ImageIO.
- Testes de dados e DOM, integração opcional em WebKit, amostras audiovisuais sintéticas e verificações macOS. Identificador e ícone preservados. Configuração de iPhone aplicada diretamente ao target.

A cobertura depende dos formatos que o site entrega ao WebKit. Anúncios já incorporados à imagem do vídeo, transmissões ao vivo, conteúdo protegido e mídias sem uma origem compatível permanecem fora do suporte. A versão não acrescenta push nativo. Validação com sessão real e instalação assinada pendentes.

## 0.2.2

Diagnóstico local, rótulos em rodapés e marcadores de publicidade.

## 0.2.1

Tratamento de células reutilizadas, preferência Seguindo e reprodução por gesto.

## 0.2.0

Termos clássicos, opções de Premium e workflow de IPA sem assinatura.
