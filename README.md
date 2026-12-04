# Twitter para iOS

Cliente pessoal independente para iPhone, com identidade visual clássica do Twitter.

## Requisitos definidos

- Nome exibido: Twitter.
- Pássaro azul clássico do Twitter (ativo de marca sujeito aos termos aplicáveis).
- Tema claro/escuro: seguir o sistema por padrão, com escolha interna opcional.
- Feed Seguindo como tela inicial e em ordem cronológica.
- Ocultar posts promovidos e recomendações patrocinadas.
- Sem SDKs de publicidade, analytics ou rastreamento de terceiros.
- Instalação privada por sideloading, sem publicação na App Store.

## Arquitetura inicial

O protótipo usa SwiftUI + WKWebView e abre a sessão do site diretamente no iPhone. O login ocorre dentro do próprio WebView; o projeto não solicita, exporta nem armazena manualmente senha ou cookies. Um filtro de interface tenta selecionar Seguindo e ocultar elementos promovidos identificados pelo site.

## Estado e limitações

Este é um esqueleto inicial, ainda não validado em iPhone. Os seletores do site podem mudar. A seleção automática de Seguindo e a remoção de publicidade precisam ser testadas numa sessão real antes de serem consideradas funcionais.

A integração não é oficial. O uso de clientes modificados ou automação de interface pode contrariar os termos do X e expor a conta a limitações. Não há garantia de continuidade.

## Desenvolvimento

A compilação iOS requer macOS com Xcode. Consulte [ios/README.md](ios/README.md).

## Créditos e referências

- Apple SwiftUI e WebKit: https://developer.apple.com/documentation/
- Projeto de referência Robin, de Billy Lo, licença MIT: https://github.com/billylo1/Robin
- Minimal Theme for Twitter / X, licença MIT: https://github.com/typefully/minimal-twitter
- Logo clássico Twitter (2012–2023), fonte e licença Apache 2.0 indicadas no Wikimedia Commons: https://commons.wikimedia.org/wiki/File:Logo_of_Twitter.svg

Este projeto é independente e não é afiliado, patrocinado ou endossado pelo Twitter/X.
