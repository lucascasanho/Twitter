# Avisos de terceiros

## Pássaro clássico do Twitter

- AppIcon 0.4.0 usa o mesmo traçado vetorial em branco centralizado sobre o fundo #1DA1F2, dimensionado conforme a referência fornecida.
- Autor/origem do SVG: Twitter, Inc., repositório twitter/opensource-website, arquivo static/assets/twitter-logo.svg: https://github.com/twitter/opensource-website/blob/main/static/assets/twitter-logo.svg
- Adaptação incluída em ios/Twitter/Assets.xcassets/TwitterBird.imageset/twitter-bird.svg: cor alterada para o azul da marca (#1DA1F2); a forma é a do ativo oficial.
- Licença declarada pelo repositório upstream: Apache License 2.0. Texto: https://www.apache.org/licenses/LICENSE-2.0. A licença de copyright não concede direitos de marca; o pássaro e o nome Twitter continuam sendo marcas/ativos da Twitter, Inc. Verifique a autorização e as diretrizes de marca antes de redistribuir.
- O aplicativo é independente, pessoal e não é afiliado, patrocinado ou endossado pelo Twitter/X.

## Referências arquiteturais (não são dependências)

- Robin, de Billy Lo: https://github.com/billylo1/Robin — licença MIT; copyright Billy Lo. Consultado como referência de arquitetura SwiftUI/WKWebView. Nenhum código do Robin foi copiado ou incluído.
- Minimal Theme for Twitter / X, de Mailbrew Inc.: https://github.com/typefully/minimal-twitter — licença MIT; copyright Mailbrew Inc. Consultado como referência de interface. Nenhum código foi copiado ou incluído.
- As referências a projetos MIT não significam que esses projetos sejam dependências deste aplicativo.

## Frameworks Apple

SwiftUI, WebKit e os demais frameworks do SDK Apple são fornecidos e licenciados pela Apple. Consulte https://developer.apple.com/documentation/ e os termos do SDK instalado.

## Serviços e dependências

O aplicativo carrega x.com via WKWebView. Não inclui SDK de API do X, serviços externos próprios, bibliotecas Swift de terceiros, publicidade, analytics ou rastreamento. Não usa endpoints privados. A navegação e a sessão continuam sujeitas aos termos e às políticas do X.
# Third-party notices

## Twitter bird logo

- Original source: Twitter, Inc., `twitter/opensource-website`, `static/assets/twitter-logo.svg`.
- Source URL: https://github.com/twitter/opensource-website/blob/main/static/assets/twitter-logo.svg
- This project includes a color adaptation of the official white bird SVG, recolored to Twitter blue (#1DA1F2).
- The source file is distributed under the Apache License, Version 2.0, according to the upstream repository's license.
- License: https://www.apache.org/licenses/LICENSE-2.0
- The bird is a trademark/brand asset of Twitter. This personal, unofficial client is not affiliated with or endorsed by Twitter/X.

## Architectural reference

- Robin by Billy Lo: https://github.com/billylo1/Robin
- License: MIT.
- Referenced for the general approach of a native iOS WKWebView with client-side timeline filters. No Robin source code has been copied into this repository at this stage.

## Apple frameworks

- SwiftUI and WebKit are Apple's frameworks and are used under the terms of the Apple SDKs.
- Documentation: https://developer.apple.com/documentation/
