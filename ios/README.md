# Cliente Twitter para iOS

Aplicativo pessoal independente para iPhone, com identidade visual clássica do Twitter. Esta implementação é um invólucro SwiftUI/WebKit do site x.com, não um cliente nativo de APIs do X.

## Estado e arquitetura

- SwiftUI implementa a interface, tema e preferências persistidas com AppStorage.
- TwitterWebView encapsula WKWebView e usa o armazenamento padrão de sessão do WebKit.
- O script local tenta preferir o feed Seguindo e aplica filtros configuráveis a identificadores específicos do DOM.
- A interface inclui atualização por recarga e estados de carregamento/erro.
- XcodeGen gera o projeto a partir de project.yml. A aplicação não tem dependências Swift de terceiros.

O código ainda não foi validado em um Mac ou iPhone. Curtidas, respostas, republicações, criação de posts, perfil, mídia e links só estarão disponíveis quando o próprio site oferecer esses recursos dentro do WKWebView; não são implementações nativas verificadas.

## Integração e limitações

WKWebView carrega o site público e não oferece por si só uma API oficial. O X controla login, conteúdo e compatibilidade e pode alterar a página, impedir WebViews, apresentar verificações ou mudar a navegação. Os seletores usados para promoção e recomendações são experimentais: anúncios podem permanecer e conteúdo pode ser identificado incorretamente. As opções podem ser desligadas em Configurações.

As APIs oficiais exigem cadastro de aplicativo, OAuth, permissões e estão sujeitas a cotas e alterações de disponibilidade/preço. Não foi identificada neste projeto uma integração oficial gratuita e confiável que cubra leitura cronológica completa e todas as ações. Nenhuma API paga ou endpoint privado é usado. Bibliotecas open-source não tornam endpoints não documentados estáveis ou autorizados; dependências desse tipo foram deliberadamente evitadas. O uso de um cliente não oficial pode contrariar os termos do X e expor a conta a restrições.

## Privacidade e segurança

O login ocorre dentro do site no WKWebView. O aplicativo não solicita senha, cookies ou tokens, não armazena credenciais no código nem as envia a serviços próprios. A sessão usa o armazenamento padrão do WebKit. Não há SDK de anúncios, analytics ou rastreamento. O uso continua sujeito aos termos e à política de privacidade do X.

## Requisitos e geração do projeto

- macOS com Xcode compatível com iOS 16 ou superior.
- XcodeGen (ferramenta de geração; não é dependência em tempo de execução).
- iPhone com iOS 16 ou superior; a validação alvo é o iPhone 14.

No Terminal do Mac, instale XcodeGen com Homebrew. Em seguida, a partir da pasta ios, execute <code>xcodegen generate</code> e abra o Twitter.xcodeproj gerado. No Xcode, selecione o target Twitter, configure Signing & Capabilities com uma conta Apple, conecte o aparelho e execute o app.

Para simulador iPhone 14, a partir da pasta ios, use <code>xcodebuild -project Twitter.xcodeproj -scheme Twitter -destination 'platform=iOS Simulator,name=iPhone 14' build</code>.

A instalação física exige assinatura e provisioning da Apple. Uma conta pessoal gratuita pode impor limites e expiração periódica de perfil; confirme as condições atuais no Xcode/Apple. Não há IPA pronto, publicação na App Store ou serviço pago necessário neste repositório. Windows/Linux não fornecem Xcode, compilação/assinatura iOS ou validação no aparelho.

## Verificações pendentes

Em macOS, gerar o projeto com XcodeGen, compilar no simulador e testar num iPhone 14: login e sessão após reiniciar; temas e preferências persistentes; feed Seguindo em português/inglês; filtros ligados/desligados sem ocultar posts comuns; atualização; navegação, links, imagens/vídeos e teclado; e estados sem rede. Estes testes ainda não foram executados. Não há testes automatizados de UI neste estágio.

## Créditos e licenças

SwiftUI/WebKit são frameworks Apple. O ativo clássico do pássaro e as referências arquiteturais, incluindo Robin e Minimal Theme, têm fontes e avisos em ../THIRD_PARTY_NOTICES.md. As referências não implicam código copiado. O aplicativo não é afiliado nem endossado pelo Twitter/X.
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
