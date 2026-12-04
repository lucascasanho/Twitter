# Twitter for iOS

Cliente pessoal e independente para iPhone, com identidade visual clássica do Twitter.

## Requisitos definidos

- Nome do aplicativo: Twitter.
- Identidade visual clássica (pássaro azul), sem a marca X.
- Tema claro/escuro seguindo o sistema, com preferência interna opcional.
- Sem anúncios, posts promovidos ou recomendações patrocinadas.
- Feed Seguindo como tela inicial, em ordem cronológica.
- Distribuição privada por sideloading, sem publicação na App Store.

## Arquitetura em avaliação

- Aplicativo iOS nativo em SwiftUI.
- Um serviço local no computador Windows poderá intermediar a integração não oficial, mantendo credenciais fora do aplicativo.
- Nenhuma senha ou cookie de sessão deve ser incluído no repositório, logs, screenshots ou builds.
- Começar com operações somente de leitura.

## Bloqueio técnico conhecido

A biblioteca comunitária `alarok/x-agent-sdk` documenta autenticação por cookies e oferece `homeTimeline()`, mas identifica essa timeline como **For You**, não como **Following**. Portanto, ela não atende ao requisito principal sem pesquisa e implementação adicional. Não devemos apresentar o feed Seguindo como funcional até validar uma fonte e testar o resultado real.

A integração não oficial pode contrariar os termos do X e causar limitação ou suspensão da conta. Uso por conta e risco; não há garantia de disponibilidade.

## Fases

1. Validar acesso real ao feed Seguindo sem API paga.
2. Implementar a interface SwiftUI e os temas.
3. Implementar o serviço local e o armazenamento seguro de sessão.
4. Adicionar leitura do feed, paginação e atualização manual.
5. Validar no iPhone 14.
6. Adicionar interações somente após testes e autorização explícita.

## Créditos e referências

- Apple SwiftUI: https://developer.apple.com/xcode/swiftui/
- Sideloadly: https://sideloadly.io/
- Referência técnica em avaliação: https://github.com/alarok/x-agent-sdk (MIT; projeto de terceiros, não afiliado ao Twitter/X).

Este projeto é independente e não é afiliado, patrocinado ou endossado pelo Twitter/X.
