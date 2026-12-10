# Manutenção do Twitter pessoal iOS

- Trabalhe em development; não modifique main sem pedido explícito.
- Preserve social.espelunca.twitter, AppIcon e a atribuição do ativo do pássaro; projeto não oficial. Não publique binários com marca sem avaliar autorização.
- Sem API direta do X, endpoints privados, extração de cookies ou credenciais. Login somente na página oficial; sem proxy próprio. Não desbloqueie recursos pagos.
- Centralize filtros reversíveis e específicos em ios/Twitter/ClassicPageScript.swift. Não altere conteúdo de usuários nem formulários de login; preserve composição e navegação. Não prometa cobertura de todos anúncios.
- Valide python3 -m unittest discover -s ios/tests -v, sintaxe JS, build macOS simulador e iPhone. IPA de CI sem assinatura; nunca inclua certificados ou senhas. Documente alterações em README e ios/INSTALL-WINDOWS.md, incremente versão/build e teste no dispositivo.
- 0.2.0: filtros Premium, termos clássicos, reativação de Seguindo na home, CI para IPA e guia USB. Validação de aparelho pendente.

- 2026-12-10: CI #3 falhou antes do Xcode porque a asserção do nome do app esperava oito espaços, mas a configuração global usa quatro. Corrigida a asserção, sem desativar testes nem mudar a identidade. Build e instalação ainda pendentes.

- 0.2.1: relato do primeiro teste físico: anúncios ainda visíveis e vídeos abrindo sem toque. Substituída a heurística genérica placementTracking por marcadores específicos e rótulos exatos PT/EN fora do conteúdo, com reconciliação de células recicladas (inclui li[data-index]); mídia exige gesto no WebKit e prefere inline; removido autoplay do elemento e reduzida seleção automática de Seguindo a uma tentativa por visita/reativação. Fixtures DOM adicionadas. Não há captura do DOM real do iPhone; cobertura e reprodução manual ainda precisam de teste físico.

- 0.2.2: 0.2.1 passou CI mas usuário ainda vê anúncios no aparelho. Ampliação DOM: rótulos após o corpo, rodapé de anúncio PT/EN, ícones de promoção e marcadores data-ad-disclosure em contêineres antigos e novos. Diagnóstico local sob demanda em Configurações com contagens, sem dados de conta. Mantidos bundle ID, login e opções de vídeo. Referências de formatos: https://github.com/uBlockOrigin/uAssets/issues/20792 e https://www.reddit.com/r/uBlockOrigin/comments/1xpn7nv/ublock_origin_doesnt_block_ads_on_x_twitter/. Ainda não validado no DOM real autenticado; possíveis lacunas de anúncio e espaços vazios do feed virtualizado.
