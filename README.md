# Twitter para iOS

Cliente pessoal independente para iPhone, com identidade visual clássica do Twitter. O projeto é um invólucro SwiftUI/WebKit do site; não é um cliente nativo de APIs do X e ainda exige validação em macOS e dispositivo real.

## Estado atual

O aplicativo abre x.com/home em WKWebView, mantém a sessão no armazenamento padrão do WebKit e oferece tema, atualização e preferências locais para a tentativa de selecionar Seguindo e ocultar alguns elementos identificados pelo site. Essas regras são experimentais. Não há garantia de cronologia, remoção completa de anúncios, compatibilidade contínua ou funcionamento do login em todas as versões do site.

## Arquitetura

- SwiftUI implementa a interface, as configurações persistidas e os estados de carregamento/erro.
- TwitterWebView encapsula WKWebView, preservando a sessão no WKWebsiteDataStore padrão.
- Um script local inspeciona somente o DOM renderizado para aplicar filtros configuráveis. Ele não acessa endpoints privados, não exporta credenciais e não envia dados a um servidor deste projeto.
- XcodeGen gera o projeto Xcode a partir de ios/project.yml.

## Integração e limitações do X

WKWebView pode carregar o site público x.com e oferecer a interface que o próprio site disponibilizar. Isso não equivale a uma integração oficial: autenticação, feed, ações, mídia, links e navegação dependem do comportamento e das políticas do site; pop-ups, verificações de segurança ou futuras mudanças podem interromper a experiência.

As APIs oficiais exigem cadastro de aplicativo, OAuth, permissões e estão sujeitas a planos, cotas e alterações comerciais do X. Este projeto não integra APIs pagas nem declara existir uma combinação oficial gratuita que ofereça leitura cronológica completa, escrita e todas as ações deste aplicativo. Não são usados endpoints privados. Bibliotecas e clientes open-source não tornam endpoints não documentados estáveis ou autorizados; não foi incluído código de Robin nem de Minimal Theme.

Os filtros são heurísticos e locais: podem deixar passar publicidade/recomendações, ocultar elementos que o site reutilize ou deixar de funcionar se os identificadores mudarem. Cada filtro pode ser desabilitado em Configurações. O usuário pode mudar o feed no próprio site; uma seleção manual de aba interrompe a tentativa automática de preferência por Seguindo durante a página atual.

## Privacidade e segurança

O login ocorre dentro do site carregado no WebKit. O aplicativo não pede senha, cookies ou tokens, não contém credenciais nem SDK de anúncios, analytics ou rastreamento e não envia dados de autenticação a serviços próprios. O conteúdo e a sessão continuam sujeitos à política de privacidade e aos termos do X. O uso de um cliente não oficial ou de automação de interface pode contrariar os termos da plataforma e resultar em restrições de conta.

## Requisitos e compilação

- macOS com Xcode compatível com iOS 16 ou superior.
- XcodeGen; nenhuma dependência Swift de terceiros é necessária.
- Para gerar e abrir o projeto: instale XcodeGen com Homebrew, execute xcodegen generate dentro de ios e abra Twitter.xcodeproj no Xcode.
- Selecione o target Twitter, configure Signing & Capabilities com sua conta Apple e compile para simulador ou iPhone conectado. Ajuste o identificador de bundle se necessário.
- A instalação em aparelho requer assinatura e provisioning da Apple; a assinatura pessoal gratuita pode ter limitações e expiração periódica. Não há IPA pré-compilado ou distribuição pela App Store.

Este ambiente de edição não dispõe de Xcode; a compilação, assinatura, instalação e validação no iPhone 14 ainda precisam ser feitas em macOS. O procedimento detalhado está em ios/README.md.

## Recursos, fontes e licenças

- SwiftUI e WebKit: frameworks Apple, sujeitos aos termos dos SDKs Apple.
- Pássaro clássico: adaptação azul do SVG oficial descrito em THIRD_PARTY_NOTICES.md; é um ativo de marca, não uma afirmação de afiliação ou endosso.
- Robin (MIT) e Minimal Theme for Twitter / X (MIT) são apenas referências arquiteturais; código não foi copiado.
- Consulte THIRD_PARTY_NOTICES.md para fontes, licenças e avisos completos.

O projeto é independente e não é afiliado, patrocinado ou endossado pelo Twitter/X.
