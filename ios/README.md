# Cliente Twitter para iOS

## Estado

Protótipo inicial criado em SwiftUI + WKWebView. Ainda não foi compilado nem testado em um iPhone físico. O filtro de interface é experimental: o site pode mudar seletores, rótulos ou navegação sem aviso.

## Requisitos de build

- macOS com Xcode 16 ou posterior.
- XcodeGen.
- iPhone com iOS 16 ou posterior (a validação será feita no iPhone 14).
- Conta Apple gratuita para assinatura de desenvolvimento pessoal.

O projeto não pode ser compilado nativamente no Windows com Xcode. O Windows pode ser usado para editar o código e para a etapa posterior de sideload, mas a assinatura iOS exige um ambiente Apple compatível.

## Gerar projeto Xcode

No Mac:

```sh
brew install xcodegen
cd ios
xcodegen generate
open Twitter.xcodeproj
```

No Xcode:
1. Abrir o target Twitter.
2. Em Signing & Capabilities, selecionar sua conta Apple em Team.
3. Conectar o iPhone por USB e confiar no computador.
4. Selecionar o iPhone como destino.
5. Executar o target para instalar e validar.

## Sideload no Windows

Depois de termos um build assinado e um arquivo IPA válido, documentaremos o procedimento de instalação pelo Sideloadly ou AltStore. Não há IPA pronto neste estágio.

## Segurança

- Login acontece no domínio x.com dentro do WKWebView.
- A sessão usa o armazenamento padrão do WebKit.
- Não exportar cookies ou tokens de autenticação.
- Nunca adicionar credenciais a arquivos do repositório.
- O protótipo não contém SDK de publicidade, analytics ou rastreamento.

## Pendências antes de considerar utilizável

- Validar a seleção real de Seguindo em português e inglês.
- Confirmar cronologia e comportamento de atualização.
- Testar remoção de posts promovidos em diferentes formatos.
- Tratar links externos, vídeos, imagens, respostas e navegação.
- Incluir os arquivos de marca do pássaro azul com os avisos de licença e marca registrada.
- Testar em iPhone 14 e corrigir problemas de layout/teclado.
- Fazer build Release e validar instalação por sideload.

## Créditos

- SwiftUI e WebKit: Apple Developer Documentation — https://developer.apple.com/documentation/
- Projeto de referência arquitetural: Robin, Billy Lo, MIT — https://github.com/billylo1/Robin
- Minimal Theme for Twitter / X, MIT — https://github.com/typefully/minimal-twitter
