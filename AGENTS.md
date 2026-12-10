# Manutenção do Twitter pessoal iOS

- Trabalhe em development; não modifique main sem pedido explícito.
- Preserve social.espelunca.twitter, AppIcon e a atribuição do ativo do pássaro; projeto não oficial. Não publique binários com marca sem avaliar autorização.
- Sem API direta do X, endpoints privados, extração de cookies ou credenciais. Login somente na página oficial; sem proxy próprio. Não desbloqueie recursos pagos.
- Centralize filtros reversíveis e específicos em ios/Twitter/ClassicPageScript.swift. Não altere conteúdo de usuários nem formulários de login; preserve composição e navegação. Não prometa cobertura de todos anúncios.
- Valide python3 -m unittest discover -s ios/tests -v, sintaxe JS, build macOS simulador e iPhone. IPA de CI sem assinatura; nunca inclua certificados ou senhas. Documente alterações em README e ios/INSTALL-WINDOWS.md, incremente versão/build e teste no dispositivo.
- 0.2.0: filtros Premium, termos clássicos, reativação de Seguindo na home, CI para IPA e guia USB. Validação de aparelho pendente.
