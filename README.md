# Twitter para iOS


Cliente pessoal independente para iPhone, com identidade visual clássica do Twitter. O projeto é um invólucro SwiftUI/WebKit do site; não é um cliente nativo de APIs do X.

## Versão 0.9.2 · build 16

A abertura normal inicia o carregamento da timeline assim que a tela é montada. O widget abre o editor rápido, cuja proteção de privacidade só cobre o conteúdo enquanto a cena estiver em segundo plano. Ao digitar no compositor web, procure **Revisar com Grok** no topo.

O menu lateral exibe as contagens reais quando o perfil as disponibiliza. Se ainda faltarem números, o app lê a página de perfil da conta ativa em uma segunda WebView usando a sessão existente. O resultado fica em memória por até cinco minutos. [Roteiro de instalação](ios/INSTALL-WINDOWS.md#versão-092--build-16)

## Versão 0.9.1 · build 15

Ao digitar em um compositor reconhecido, **Revisar com Grok** aparece na parte inferior se a página só oferecer geração de imagem. Um menu de imagem reconhecido também pode abrir a revisão. **Revisar** e **Encurtar** usam o chat do Grok após sua escolha. A disponibilidade da função de revisão embutida no compositor oficial depende do que o site entrega à sessão.

Em **Seguindo**, o WebKit permite ordenar as entradas reconhecidas de lotes cronológicos e inserir as prévias acima da leitura. A seleção de tweets, as páginas disponíveis e a aba restaurada dependem do X. [Fluxo da timeline](ios/README.md#versão-081--build-13)

## Versão 0.9.0 · build 14

O widget **Novo Tweet → Escrever** pede um único editor rápido. Um rascunho aberto tem prioridade. Para publicar, toque em **Continuar**, confira a conta no site, escolha **Inserir texto** ou **Inserir texto e mídia no X** e confira o conteúdo antes de tocar em **Tweetar**. O app só conclui a partir de uma nova confirmação do site com link para a publicação. Se o resultado for incerto, confira o perfil antes de repetir.

A revisão acompanha a barra do compositor e o menu de imagens. A sugestão depende do acesso da conta ao Grok. No menu lateral, os números aparecem quando a página fornece os dois valores da conta. Na home, o toque no aviso de novos tweets reconhecido dispensa o aviso e pode adiantar a verificação. O leitor não força a aba nem abre o seletor de ordem.

Use o **IPA completo** para testar o widget. Confira o commit em **Configurações → Sobre**. Consulte a [arquitetura e os limites de autenticação](ios/README.md#versão-090--build-14), o [roteiro no iPhone](ios/INSTALL-WINDOWS.md#versão-090--build-14) e as [evidências](AGENTS.md#090--build-14--15122026). O login continua na página oficial. O cliente personalizado não tem associação para passkeys do X.

## Versão 0.8.1 · build 13

Em **Seguindo**, o leitor agora pode inserir tweets de respostas cronológicas antes de o site montar as células. As prévias aparecem acima da leitura e abrem o tweet completo. O indicador dispensa as novidades sem ir ao topo. O passarinho de 24 pontos usa o azul clássico #1DA1F2 e é preparado no início do documento.

O app depende da aba restaurada pelo site. Quando o site abre em **Para você** ou **Popular**, o leitor não trata a lista como **Recente**. A seleção inicial universal e a entrega de todos os tweets continuam sem garantia.

Confira o build e a revisão em **Configurações → Sobre**. Veja o [fluxo de leitura](ios/README.md#versão-081--build-13), a [validação e instalação](ios/INSTALL-WINDOWS.md#versão-081--build-13) e o [registro técnico](AGENTS.md). As versões abaixo são históricas.

## Versão 0.8.0 · build 12

O cabeçalho da home usa o passarinho azul transparente de 24 pontos. Em barras reconhecidas, o desenho acompanha avatar, abas e transmissões na rolagem. O contador informa novidades carregadas e o toque o dispensa sem levar ao topo.

Escolha **Seguindo → Recente** na página oficial. O app respeita a aba do site, mantém a leitura por conta e pode incorporar lotes adicionais quando a ordem recente é reconhecida. As linhas adicionais são prévias de texto com link para o tweet completo. A cobertura depende da sessão, das respostas e das células disponibilizadas pelo site.

Toque na seta de uma mídia e confirme o download. Em **Configurações → Downloads**, acompanhe a fila ou salve o resultado em Fotos ou Arquivos. A prévia de mensagens é opcional em **Notificações**. Um contador isolado atualiza o ícone por padrão. Alertas detalhados dependem de uma interação identificável na página.

A [arquitetura atual](ios/README.md#versão-080) e o [roteiro de instalação e testes](ios/INSTALL-WINDOWS.md#versão-080--build-12) substituem os comportamentos antigos descritos abaixo, inclusive a seleção automática, o aviso técnico e a navegação pelo contador.

## Versão 0.7.0 · build 11

**Novo Tweet** abre o editor rápido pelo widget, Atalhos, controle do sistema ou Configurações. Digite, dite pelo teclado ou escolha um anexo. **Continuar** abre o compositor oficial. Confira a conta, toque em **Inserir** e confirme no site. A publicação é sempre manual. Links e atalhos nunca enviam tweets sozinhos.

**Grok** abre o menu de imagem e texto quando o controle da barra é reconhecido. A barra de revisão continua disponível. As opções Revisar e Encurtar compartilham o texto original com o chat de texto do Grok somente após um toque explícito. Confira as alterações, aplique ou mantenha o original. A revisão do iPhone funciona localmente.

**Compartilhar** permite preparar texto, link ou uma mídia em outro app. Copie o rascunho localmente e use **Colar** em Novo Tweet, ou salve um arquivo e escolha **Abrir**. Arquivos exportados contêm dados privados em formato legível. Escolha No Meu iPhone para evitar sincronização com a nuvem.

Veja [arquitetura e limites](ios/README.md#versão-070) e [assinatura, Atalhos e validação física](ios/INSTALL-WINDOWS.md#versão-070--build-11). Existe uma variante básica para assinadores que removem ou recusam extensões.

## Versão 0.6.0 · build 10

Na página inicial, o app procura **Seguindo → Recente** ao abrir, voltar do segundo plano ou puxar para atualizar. É possível trocar de aba manualmente. Se o site não confirmar a ordem ou mantiver Popular, aparece um aviso. O gesto na home agora procura a atualização incremental oferecida pelo site e preserva a página. Quando não houver esse controle, o app avisa.

O contador de novos tweets parte do mais antigo ainda não visto entre os identificados. **Voltar para onde parei** tenta recuperar o tweet na tela, abrir a cópia local ou indicar o mais próximo entre os montados. **Carregar tweets intermediários** usa a opção do próprio site quando disponível. Uma janela sem sobreposição pode indicar uma lacuna, e a ausência do aviso não garante que todos os tweets chegaram.

**Configurações → Leitura local** permite ler ou apagar os textos guardados. Se uma abertura falhar sem rede, a tela de erro oferece a última conta reconhecida. O arquivo protegido no aparelho pode incluir tweets de contas protegidas visíveis na sua sessão. Guarda até 300 itens por conta em até três contas identificadas pelo nome de usuário. Limpe as cópias antes de compartilhar o aparelho. Imagens e vídeos dependem do cache do WebKit. A leitura local é parcial e pode ficar desatualizada.

Consulte [arquitetura, testes e limites](ios/README.md#timeline-060) e [validação no iPhone](ios/INSTALL-WINDOWS.md). O site controla quais tweets recebe, quais células mantém montadas e como pagina.

## Versão 0.5.1

Escreva no compositor e toque em **Revisar texto** na barra do app. O iPhone monta um rascunho editável em português com sugestões de ortografia, acentuação, maiúsculas e espaçamento. Compare com o original e toque em **Aplicar**. Confira o resultado antes de publicar. O ícone de imagens do site continua separado.

Para pedir uma revisão de gramática, clareza, tamanho ou tom, escolha o objetivo e toque em **Enviar ao Grok para revisar**. Essa ação compartilha a versão que você está vendo com o chat de texto do Grok. O app tenta preencher e enviar um pedido em um chat vazio e trazer a resposta para a prévia. Pode ser necessário entrar no Grok. O acesso depende da conta e da interface web. Se a resposta não for reconhecida, use a seleção manual. O app não publica tweets automaticamente.

## Versão 0.5.0

**Áudio.** Na página inicial, inclusive em Seguindo, vídeos comuns e áudio ficam bloqueados. GIFs reconhecidos podem animar sem som. Use **Abrir tweet** para assistir a um vídeo com um toque fora do feed. A sessão de áudio ambiente do iOS permite misturar a reprodução com outros apps e respeita o modo silencioso. A verificação de notificações em segundo plano suspende toda a mídia.

O fluxo de revisão manual desta versão foi substituído na 0.5.1.

**Vídeos e GIFs.** A seta aparece também nos players reconhecidos antes de haver um link disponível. Toque para procurar a mídia do tweet. Se o link faltar, abra o tweet, dê play e tente de novo. O app verifica variantes compatíveis e permite salvar animações como GIF ou MP4 quando disponíveis. Lives, DRM, mídia privada de mensagens, players externos e vídeos sem arquivo compatível podem não ser salvos. Respeite os direitos de uso.

**Notificações.** A tela de preferências mostra permissões da Tela Bloqueada, Central de Notificações, banners, som e ícone, além da última sincronização. Há um contador dentro do app separado do número no ícone. O teste local agora aguarda dez segundos e exibe o resultado da consulta à fila do iOS. Um pedido aceito pelo sistema não comprova que apareceu na tela. O iOS pode atrasar ou silenciar a entrega. A assinatura gratuita e a ausência de um provedor de eventos do X impedem oferecer push remoto nesta versão.

## Versão 0.4.0

Abra **Configurações → Notificações** pelo menu lateral ou com dois toques de dois dedos. Ative **Permitir notificações** e autorize no iPhone. Escolha atividade, mensagens, número no ícone, alertas e som. **Enviar alerta de teste** agenda um aviso para cinco segundos depois, sem mudar o número de não lidas.

O número soma os contadores selecionados na navegação do site. A primeira leitura de cada aba só sincroniza o ícone. Aumentos posteriores geram um alerta por categoria. Toque para abrir a aba correspondente. Quando a contagem diminui, o aviso antigo sai da Central de Notificações. A leitura é controlada pelo site. A ausência temporária de uma aba mantém a última contagem.

Com **Verificar em segundo plano**, o app solicita ao iOS uma oportunidade para abrir a página inicial com a sessão local e consultar os mesmos indicadores. Isso usa dados. O iOS escolhe quando executar e pode suspender o WebKit. Após encerramento forçado, reabra o app. Não há servidor APNs nem push remoto do X. Uma bolinha vale 1 e um valor como 20+ conta como 20. Mudanças de layout, troca direta de conta e eventos sem aumento do contador podem causar divergências.

O ícone usa o pássaro vetorial do projeto, centralizado em branco sobre o azul clássico da referência.


## Versão 0.3.0

Puxe para atualizar. Abra as configurações no menu lateral ou com dois toques de dois dedos. Para baixar uma mídia reconhecida, use o menu do tweet, mantenha a mídia pressionada ou toque em **Baixar mídia** no player do site. Confirme no painel nativo e escolha Fotos, Arquivos ou Compartilhar. Use somente conteúdo que tenha permissão para salvar.

Consulte [mudanças e limites](CHANGELOG.md), [testes e manutenção](AGENTS.md) e [instalação privada no Windows](ios/INSTALL-WINDOWS.md). O IPA do Actions requer assinatura pessoal.

## Estado atual


O aplicativo abre x.com/home em WKWebView, mantém a sessão no armazenamento padrão do WebKit e oferece tema, atualização e preferências locais para acompanhar Seguindo e ocultar alguns elementos identificados pelo site. Essas regras são experimentais. Não há garantia de cronologia, remoção completa de anúncios, compatibilidade contínua ou funcionamento do login em todas as versões do site.


## Arquitetura


- SwiftUI implementa a interface, as configurações persistidas e os estados de carregamento/erro.
- TwitterWebView encapsula WKWebView e preserva a sessão no WKWebsiteDataStore padrão.
- Scripts locais filtram as respostas já solicitadas pelo site e o DOM renderizado. O download nativo, confirmado pelo usuário, aceita somente mídia do CDN do Twitter. Não acessa endpoints privados, não exporta credenciais e não envia dados a um servidor deste projeto.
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


O GitHub Actions compila no macOS. A instalação no iPhone 14 exige assinatura pessoal. O procedimento detalhado está em ios/README.md.


## Funcionalidades e limitações conhecidas


A interface do site dentro do WebView é responsável por perfil, publicações, respostas, curtidas, republicações, mídia e links; não são implementações nativas verificadas. Teste login e sessão após reiniciar, tema e filtros, seleção de feed em português/inglês, atualização, navegação, teclado e erros de rede antes do uso diário. Os testes sintéticos não substituem a validação da interface em um aparelho autenticado. O ícone clássico permanece no catálogo de recursos. A barra superior nativa foi removida.


## Recursos, fontes e licenças


SwiftUI e WebKit são frameworks Apple. O pássaro clássico é uma adaptação azul do SVG oficial descrito em THIRD_PARTY_NOTICES.md e permanece um ativo de marca. Robin (MIT) e Minimal Theme (MIT) são referências arquiteturais, sem código copiado. Consulte THIRD_PARTY_NOTICES.md para fontes, licenças e avisos.

## Versão 0.2.0

Filtros locais de ofertas Premium, rótulos clássicos e preferência Seguindo na abertura/retorno à tela inicial. Não modifica o app oficial nem libera serviços pagos. Instruções de instalação e atualização: [Windows por USB](ios/INSTALL-WINDOWS.md). Os filtros residem em `ios/Twitter/ClassicPageScript.swift`. O código usa o site oficial, que realiza suas próprias comunicações de rede. Build e testes físicos precisam ser verificados.

## 0.2.1

Melhorias experimentais na detecção de anúncios rotulados PT/EN e nas células de feed recicladas; reprodução exige gesto pelo WebKit, com vídeo inline. Seleção de Seguindo limitada a uma tentativa por visita/reativação. Testes de DOM sintético em CI. A efetividade no X real precisa ser validada no iPhone.

## 0.2.2

Amplia detecção local de anúncios com rodapés PT/EN, ícones e marcadores disclosure. Configurações → Diagnóstico de anúncios mostra contagens da tela atual. Filtros não garantem remover todos os formatos; sem API direta nem captura de credenciais.
