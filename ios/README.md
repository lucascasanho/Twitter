# Cliente Twitter para iOS

Aplicativo pessoal independente para iPhone, com identidade clássica do Twitter. O app é um invólucro SwiftUI/WebKit do site x.com, não uma implementação nativa do X API.

## Arquitetura e funcionalidades

- ComposerScript informa se há um rascunho visível. Só transfere o texto ao tocar no botão nativo de revisão. DraftProofreader e UITextChecker geram uma prévia local. A opção de enviar ao Grok abre o chat web em outro WKWebView, preenche um campo de texto vazio e tenta enviar uma vez. A resposta só retorna automaticamente se contiver os delimitadores exclusivos do pedido. O app não armazena uma chave de IA nem persiste o rascunho. O serviço pode manter o histórico de conversas. Aplicar requer confirmação e verifica se o rascunho original continua intacto.
- MediaPageScript associa o player a variantes por tweet ou identificador da mídia, inclusive pelo poster e pelos recursos que o site já carregou. O botão pode surgir antes da mídia. O painel nativo diferencia falta de arquivo, falha de rede e recusa do CDN. A presença do botão não garante uma fonte compatível.
- NotificationService usa UserNotifications e guarda localmente só preferências e contagens de atividade e mensagens. UnreadState mantém a primeira leitura silenciosa, compara cada aba separadamente e calcula o número no ícone. UnreadScript executa em um mundo isolado do WebKit e lê apenas indicadores da navegação.
- UnreadRefresh usa BGAppRefreshTask opcional. A partir de 30 minutos da solicitação, o iOS pode permitir uma visita à página inicial com o mesmo armazenamento local. A verificação termina ao estabilizar, expirar ou voltar ao primeiro plano. Não abre mensagens, não recebe push remoto e não garante periodicidade.
- ContentView fornece a navegação, aparência, configurações e estados de carregamento/erro.
- Preferências de tema, preferência de feed e filtros são persistidas com AppStorage.
- TwitterWebView encapsula WKWebView, usa WKWebsiteDataStore padrão para preservar a sessão e injeta filtros locais configuráveis no documento principal.
- A preferência por Seguindo tenta selecionar essa aba, respeitando a seleção manual do usuário. Os seletores DOM são experimentais e sujeitos a mudanças.
- A interface carregada pelo site é responsável por perfil, publicações, respostas, curtidas, republicações, mídia e links; não são funcionalidades nativas validadas pelo projeto.
- O AppIcon está no catálogo de recursos. A barra superior foi removida na versão 0.3.0.

## Avaliação técnica da integração

WKWebView pode carregar x.com e apresentar os recursos que o próprio site disponibilizar nesse contexto. Ele não fornece acesso a API oficial. Login, cookies de sessão, navegação, pop-ups e compatibilidade são controlados pelo site. Mudanças, verificações de segurança ou restrições a WebViews podem interromper o app.

A documentação oficial atual descreve X API v2 como pay-per-usage/credit-based e lista recursos de posts, timelines, usuários e publicação. Como isso não é uma dependência sem custo previsível, o app não usa a API. Não foram implementados endpoints privados nem bibliotecas que os encapsulam. Consulte [visão geral oficial da X API](https://docs.x.com/x-api/getting-started/about-x-api), [preços](https://docs.x.com/x-api/getting-started/pricing) e [política para desenvolvedores](https://docs.x.com/developer-terms/policy); disponibilidade, preços e políticas podem mudar.

Robin e Minimal Theme são projetos open-source usados apenas como referências arquiteturais, sem código copiado ou dependências. Clientes/servidores não oficiais podem depender de scraping ou endpoints não documentados e trazem risco de quebra, bloqueio, violação de termos e custo de hospedagem; não foram escolhidos como backend.

Filtros locais não garantem remoção de todo anúncio. Os identificadores de publicidade e módulos de sugestões podem mudar ou ser reutilizados pelo site. As duas opções são independentes e podem ser desativadas em Configurações. O filtro de recomendações atua somente sobre módulos reconhecidos, não sobre publicações comuns.

## Privacidade e segurança

O login ocorre dentro do site no WKWebView. O app não solicita senha, cookies ou tokens, não armazena credenciais no código nem as envia a serviços próprios. A sessão usa o armazenamento padrão do WebKit. Não há SDKs de anúncios, analytics ou rastreamento, nem dependências Swift de terceiros. O app não chama endpoints privados nem APIs pagas.

## Requisitos

- macOS com Xcode compatível com iOS 16 ou superior.
- XcodeGen, apenas para gerar o projeto; nenhuma dependência em tempo de execução.
- iPhone com iOS 16 ou superior. A validação alvo é o iPhone 14.

## Gerar, compilar e instalar

1. No macOS, instale XcodeGen com Homebrew.
2. No Terminal, entre em ios e execute <code>xcodegen generate</code>; isso gera Twitter.xcodeproj.
3. Abra o projeto no Xcode, selecione o target Twitter e configure sua equipe Apple em Signing & Capabilities.
4. Para simulador iPhone 14, em ios execute <code>xcodebuild -project Twitter.xcodeproj -scheme Twitter -destination 'platform=iOS Simulator,name=iPhone 14' build</code>.
5. Para instalar no iPhone, conecte e confie no aparelho, escolha-o como destino e execute o app no Xcode. A instalação requer assinatura/provisioning Apple; contas gratuitas podem impor limites e expiração periódica, sujeitos às regras atuais da Apple.

O workflow está configurado para produzir IPA sem assinatura; veja [instalação Windows](INSTALL-WINDOWS.md). O Actions executa a compilação em macOS. Valide a instalação assinada em um iPhone.

## Validação pendente

No macOS, gerar o projeto, compilar para simulador, instalar no iPhone 14 e verificar login/sessão após reinício, tema, persistência dos toggles, seleção do feed em português e inglês, filtros on/off sem ocultar posts comuns, atualização, navegação, mídia, teclado e erros de rede. A suíte usa exemplos sintéticos. Um teste real com a conta autenticada continua necessário.

## Créditos

SwiftUI e WebKit: frameworks Apple. Fontes, licenças e avisos do pássaro clássico e referências estão em ../THIRD_PARTY_NOTICES.md. O projeto é independente, sem afiliação ou endosso do Twitter/X.

## Manutenção

Veja [AGENTS.md](../AGENTS.md) para a divisão entre TimelineScript, ClassicPageScript, MediaPageScript e os módulos nativos de mídia. O download só começa após confirmação, sem reutilizar a sessão de navegação. Não altere o bundle ID. O filtro Premium oculta apenas ofertas identificadas e não concede recursos pagos. O app tenta selecionar Seguindo no retorno à tela inicial sem interromper diálogos ou composição. Veja o checklist em INSTALL-WINDOWS.md.

## Timeline 0.6.0

### Auditoria e arquitetura

Na base 40f301a, ContentView controla a reativação e as preferências. TwitterWebView mantém a sessão padrão, navegação e gesto de atualizar. ClassicPageScript observa controles e células recicladas. TimelineScript atua na leitura de respostas fetch (json/text) e XMLHttpRequest. A página pede e pagina os tweets, inclusive nos formatos de home reconhecidos como HomeTimeline e HomeLatestTimeline. O app não tem cliente da API, gerador de cursores, acesso ao estado interno do React nem garantia sobre a disponibilidade desses formatos. A verificação em segundo plano de notificações permanece separada.

A [ajuda do X](https://help.x.com/en/using-x/x-timeline) descreve a persistência da última aba e a [descrição de Seguindo](https://help.x.com/en/resources/recommender-systems/for-you-home-timeline-recommendations) indica cronologia inversa. Não foi identificada uma preferência pública documentada para fixar o submenu Recente no WebKit. A [API oficial de timelines](https://docs.x.com/x-api/posts/timelines/introduction) é outra integração e não é usada. O app não altera parâmetros de rede, inventa cursores nem faz chamadas privadas.

Como referência técnica foram examinados [TimelineViewModel, TimelineDatasource, TimelineCache, TimelineListView e TimelineUnreadStatusesObserver do Ice Cubes](https://github.com/Dimillian/IceCubesApp/tree/98098b9c4b5928f89f338203193c2bf40ab7f38c/Packages/Timeline/Sources/Timeline). Ideias aproveitadas incluem manter lacunas explícitas, separar cache e leitura por conta e guardar o identificador visível durante inserções. O cliente Mastodon controla sua própria lista e pode pedir intervalos por ID. Aqui o WebKit depende da página. Implementação independente, sem cópia de código AGPL ou elementos visuais.

### Funcionamento e limites

- ClassicPageScript.swift procura as abas PT/EN e uma dupla de controles Recente e Popular. Só seleciona a primeira opção cronológica reconhecida. A preferência existente é reversível. Na falta de confirmação, há aviso. Novos nomes, menus, login e o carregamento assíncrono do X podem impedir a seleção. A filtragem de recomendações só utiliza sinais explícitos. Não se infere quem o usuário segue.
- TimelineScript.swift mantém os filtros anteriores e só ordena sequências de tweets simples com data e ID reconhecidos em HomeLatestTimeline. Usa a data externa do evento, inclusive retweet, e desempata por ID decimal sem perda de precisão. Mantém os valores de classificação nas posições de exibição, sem reordenar módulos de conversa ou atravessar cursores. Não substitui as datas por métricas. Mantém até 400 associações de retweets para reconhecer o evento pelo link de quem compartilhou. Sem esse vínculo, o DOM fornece o tweet original. O site pode ordenar novamente os dados, misturar formatos ou paginar de outra forma.
- ReadingScript.swift roda no mundo isolado do WebKit. Acompanha artigos reconhecidos após os filtros. Mantém em memória até 600 identificadores recentes por coleção. Ao mudar o conteúdo ou o tamanho medido por ResizeObserver, procura o mesmo ID e compensa a diferença de altura na tela. Durante um gesto de leitura, a nova posição passa a ser a âncora. Não remove nós do React. O indicador conta eventos novos montados desde o último topo conhecido. Pode haver subcontagem em entregas fora de ordem, em listas virtualizadas e quando o site não exibe o lote. A fila de não lidos não é um histórico permanente.
- Uma janela estritamente mais nova e sem sobreposição sinaliza possível lacuna. O botão usa o controle explícito de mais tweets da página. O marcador permanece até reaparecer a fronteira conhecida. Isso não comprova que todos os itens foram entregues. O site decide a paginação. O gesto na home tenta a ação incremental e reaplica a preferência. A rotina automática reage à disponibilidade do controle, exige página ativa e rede, evita edição, economia de dados e 2G quando detectáveis. Aguarda ao menos 30 s entre ações e amplia a espera sem progresso e diante de 429/5xx observáveis, incluindo Retry-After. Não controla as requisições próprias do X. Não há atualização periódica do feed com o app suspenso.
- ReadingCache.swift e ReadingStore.swift guardam a última posição, hora de leitura, topo, possível lacuna e cópias de texto já exibido. Cada nome de usuário reconhecido na navegação tem uma seção no arquivo following-recent-v1.json em Application Support. Escrita atômica serial com proteção completa do iOS e exclusão do backup. Até três contas, até 220 itens mais novos e até 80 em torno da âncora, com até 3.000 unidades UTF-16 de texto por item. O nome de usuário pode mudar ou ser reutilizado. Sem identificação, a leitura é temporária. Saída reconhecida apaga o arquivo. A limpeza manual apaga as cópias atuais e uma nova leitura pode criar outro cache. Fotos, vídeos e GIFs continuam sujeitos ao cache padrão do WebKit.
- ContentView.swift e TwitterWebView.swift integram ciclo de vida, gesto, ponte isolada, preferências e lista local preguiçosa. Uma cópia pode incluir conteúdo posteriormente alterado ou excluído. Se a âncora não estiver montada, o botão oferece o texto guardado ou a data mais próxima disponível. Não é possível distinguir exclusão de virtualização. A posição exata depende da célula e do espaço de rolagem. Na lista local o alvo é alinhado pelo ID. Não há garantia de gravação após encerramento abrupto, aparelho bloqueado ou disco cheio. Apenas a recuperação de falha do processo web pode recarregar automaticamente a home.
- Ao atualizar o site, valide o escopo das abas, os links de perfil, os tempos, os marcadores dos tweets, o esquema das respostas e a reciclagem de células com exemplos sintéticos. Para mudanças incompatíveis do cache, migre o formato ou altere a chave de versão e remova a cópia antiga. Preserve identificador, assinatura e preferências. Para recuperar a base anterior, siga o rollback no guia de instalação.
