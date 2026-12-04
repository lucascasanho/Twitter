# Twitter para iOS

Aplicativo pessoal para iPhone, com interface nativa SwiftUI e sessão do site X carregada em WKWebView.

## Requisitos

- Nome exibido: Twitter.
- Tema do sistema por padrão; opção interna para claro/escuro.
- Feed Seguindo como padrão, com tentativa de ocultar a aba Para você.
- Ocultar conteúdo promovido identificado pelo site.
- Sem SDKs de publicidade, analytics ou rastreamento de terceiros.
- Login realizado diretamente em x.com dentro do WebView. Não exportar cookies nem senha.

## Estado atual

Este é um esqueleto inicial. Os seletores do site e a seleção automática da aba precisam ser testados em uma sessão real. Não considerar o filtro de anúncios ou o feed cronológico garantidos até validação no iPhone.

## Compilar

A compilação iOS exige macOS com Xcode. No Mac:

```sh
brew install xcodegen
cd ios
xcodegen generate
open Twitter.xcodeproj
```

No Xcode, selecionar o iPhone conectado, escolher uma equipe de assinatura pessoal e executar o projeto. A assinatura gratuita exige renovação periódica.

## Segurança e limitações

- A sessão fica no armazenamento padrão do WKWebView.
- Não cole cookies, tokens ou senhas em issues, commits ou conversas.
- O site pode mudar o HTML e quebrar os filtros.
- A automação de interface e o uso de endpoints privados podem contrariar os termos do X. Este primeiro protótipo evita chamadas diretas a endpoints privados, mas continua sendo um cliente não oficial.

## Créditos

- SwiftUI e WKWebView: Apple Developer Documentation — https://developer.apple.com/documentation/
- Projeto de referência: Robin, de Billy Lo, licença MIT — https://github.com/billylo1/Robin
- Minimal Theme for Twitter / X, licença MIT — https://github.com/typefully/minimal-twitter

Este projeto é independente e não é afiliado, patrocinado ou endossado pelo Twitter/X.
