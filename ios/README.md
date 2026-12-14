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
