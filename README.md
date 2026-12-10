# Twitter para iOS


Cliente pessoal independente para iPhone, com identidade visual clássica do Twitter. O projeto é um invólucro SwiftUI/WebKit do site; não é um cliente nativo de APIs do X.


## Estado atual


O aplicativo abre x.com/home em WKWebView, mantém a sessão no armazenamento padrão do WebKit e oferece tema, atualização e preferências locais para tentar selecionar Seguindo e ocultar alguns elementos identificados pelo site. Essas regras são experimentais. Não há garantia de cronologia, remoção completa de anúncios, compatibilidade contínua ou funcionamento do login em todas as versões do site.


## Arquitetura


- SwiftUI implementa a interface, as configurações persistidas e os estados de carregamento/erro.
- TwitterWebView encapsula WKWebView e preserva a sessão no WKWebsiteDataStore padrão.
- Um script local inspeciona o DOM renderizado para aplicar filtros configuráveis. Não acessa endpoints privados, não exporta credenciais e não envia dados a um servidor deste projeto.
- XcodeGen gera o projeto a partir de ios/project.yml.


## Integração e limitações do X


WKWebView pode carregar o site público x.com e oferecer a interface que o próprio site disponibilizar. Isso não equivale a uma integração oficial: autenticação, feed, ações, mídia, links e navegação dependem do comportamento e das políticas do site; pop-ups, verificações de segurança ou futuras mudanças podem interromper a experiência.


A documentação oficial atual do X descreve a API v2 como pay-per-usage/credit-based e lista recursos como timelines, posts, usuários e publicação. Esse modelo não satisfaz o requisito de não gerar custos inesperados; por isso não é usado. Não foi identificada uma opção oficial gratuita que cubra com confiabilidade o conjunto de recursos desejado. Não são usados endpoints privados. Confira [visão geral da API do X](https://docs.x.com/x-api/getting-started/about-x-api) e [preços da API](https://docs.x.com/x-api/getting-started/pricing); disponibilidade e preços podem mudar.


A [política oficial para desenvolvedores](https://docs.x.com/developer-terms/policy) regula o uso da API e do conteúdo do X e pode ser alterada. O app não chama a API, mas o acesso ao site e o uso de um cliente não oficial continuam sujeitos aos termos e políticas do X. Bibliotecas open-source não tornam endpoints não documentados estáveis ou autorizados; Robin e Minimal Theme são apenas referências, sem código copiado.


Os filtros são heurísticos e locais: podem deixar passar publicidade/recomendações, ocultar elementos que o site reutilize ou deixar de funcionar se os identificadores mudarem. Cada filtro pode ser desabilitado em Configurações. O usuário pode mudar o feed no próprio site; uma seleção manual de aba interrompe a tentativa automática de preferência por Seguindo durante a página atual.


## Privacidade e segurança


O login ocorre dentro do site carregado no WebKit. O aplicativo não pede senha, cookies ou tokens, não contém credenciais nem SDK de anúncios, analytics ou rastreamento e não envia dados de autenticação a serviços próprios. O conteúdo e a sessão continuam sujeitos à política de privacidade do X. Clientes não oficiais podem trazer riscos de instabilidade, bloqueio ou restrições de conta.


## Requisitos e compilação


- macOS com Xcode compatível com iOS 16 ou superior.
- XcodeGen; nenhuma dependência Swift de terceiros é necessária.
- Instale XcodeGen com Homebrew, execute xcodegen generate dentro de ios e abra o Twitter.xcodeproj gerado.
- No Xcode, selecione o target Twitter, configure Signing & Capabilities com uma conta Apple, conecte o iPhone e execute o app.
- Para simulador iPhone 14, em ios execute xcodebuild -project Twitter.xcodeproj -scheme Twitter -destination 'platform=iOS Simulator,name=iPhone 14' build.
- Instalação física exige assinatura/provisioning Apple. Conta pessoal gratuita pode ter limites e expiração periódica; confirme as regras atuais no Xcode/Apple. O workflow foi configurado para gerar um IPA sem assinatura; não há distribuição pela App Store.


Este ambiente não dispõe de Xcode; compilação, assinatura, instalação e validação no iPhone 14 precisam ser feitas em macOS. O procedimento detalhado está em ios/README.md.


## Funcionalidades e limitações conhecidas


A interface do site dentro do WebView é responsável por perfil, publicações, respostas, curtidas, republicações, mídia e links; não são implementações nativas verificadas. Teste login e sessão após reiniciar, tema e filtros, seleção de feed em português/inglês, atualização, navegação, teclado e erros de rede antes do uso diário. Esses testes ainda não foram executados; não há testes automatizados de UI neste estágio. O pássaro está no cabeçalho e existe um AppIcon no catálogo de recursos.


## Recursos, fontes e licenças


SwiftUI e WebKit são frameworks Apple. O pássaro clássico é uma adaptação azul do SVG oficial descrito em THIRD_PARTY_NOTICES.md e permanece um ativo de marca. Robin (MIT) e Minimal Theme (MIT) são referências arquiteturais, sem código copiado. Consulte THIRD_PARTY_NOTICES.md para fontes, licenças e avisos.

## Versão 0.2.0

Filtros locais de ofertas Premium, rótulos clássicos e preferência Seguindo na abertura/retorno à tela inicial. Não modifica o app oficial nem libera serviços pagos. Instruções de instalação e atualização: [Windows por USB](ios/INSTALL-WINDOWS.md). Os filtros residem em `ios/Twitter/ClassicPageScript.swift`. O código usa o site oficial, que realiza suas próprias comunicações de rede. Build e testes físicos precisam ser verificados.

## 0.2.1

Melhorias experimentais na detecção de anúncios rotulados PT/EN e nas células de feed recicladas; reprodução exige gesto pelo WebKit, com vídeo inline. Seleção de Seguindo limitada a uma tentativa por visita/reativação. Testes de DOM sintético em CI. A efetividade no X real precisa ser validada no iPhone.

## 0.2.2

Amplia detecção local de anúncios com rodapés PT/EN, ícones e marcadores disclosure. Configurações → Diagnóstico de anúncios mostra contagens da tela atual. Filtros não garantem remover todos os formatos; sem API direta nem captura de credenciais.
