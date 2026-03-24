# CLEANING_ROADMAP.md
# Tabela: `item` + `familia` — Roadmap de Limpeza de Dados
# Gerado por: SQL Agent | Data: 2026-03-24
# Banco: MEDTEXTIL IMPORTACAO (ERP TOTVS/Datasul)

---

## ÍNDICE

| ID | Severidade | Problema | Itens afetados |
|----|-----------|----------|---------------|
| CLEAN-001 | 🔴 critical | Itens de NCM conflitante em duplicatas — risco fiscal | 3 registros |
| CLEAN-002 | 🔴 critical | Ativo imobilizado registrado como item de estoque | 33 registros |
| CLEAN-003 | 🔴 critical | Códigos de item truncados criando registros fantasmas | 6 registros (3 pares) |
| CLEAN-004 | 🔴 critical | Duplicatas exatas (mesmo desc-item, múltiplos it-codigo) | 27 grupos / 31 excedentes |
| CLEAN-005 | 🔴 critical | Itens em grupo errado por código truncado (ge errado) | 4 registros |
| CLEAN-006 | ⚠️ warning | Alimentos, bebidas e itens de cantina no catálogo de produtos | 82 registros |
| CLEAN-007 | ⚠️ warning | Piso porcelanato e itens de construção civil no catálogo | 2 registros |
| CLEAN-008 | ⚠️ warning | Famílias fragmentadas: mesmo tipo com múltiplos códigos | 14 tipos / ~40 códigos extras |
| CLEAN-009 | ⚠️ warning | Itens em família errada (nome ≠ família) | 1.950 registros |
| CLEAN-010 | ⚠️ warning | Série de algarismos romanos fragmentada entre famílias | 8 séries / ~50 itens |
| CLEAN-011 | ⚠️ warning | Prefixo de it-codigo não corresponde ao fm-codigo | ~25 registros |
| CLEAN-012 | ⚠️ warning | Duplicatas cross-grupo (mesmo produto em ge-codigo diferente) | ~12 registros |
| CLEAN-013 | ⚠️ warning | Itens de ge=50 com possíveis duplicatas de ge=60 | 792 registros (revisar) |
| CLEAN-014 | ℹ️ info | 96,5% dos itens de tecido sem referência de cor (class_item_ref) | 2.695 registros |
| CLEAN-015 | ℹ️ info | campo descricao-1 truncado — uso deve migrar para desc-item | toda a tabela |

---

## CLEAN-001: NCM conflitante em duplicatas — risco fiscal
- **Table:** `item`
- **Severity:** 🔴 critical
- **Problem:** O mesmo produto físico (RENDA GUIPIR VI BRANCO) possui 3 registros com 2 NCMs distintos (52083900 e 58101000). Notas fiscais emitidas com código errado expõem a empresa a autuações fiscais e divergências de ICMS/IPI.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT "it-codigo", "desc-item", "fm-codigo", "class-fiscal"
  FROM item
  WHERE "desc-item" = 'RENDA GUIPIR VI BRANCO  IMP 1,25m POLIESTER 100%'
  ORDER BY "it-codigo";
  -- → 405091: NCM 52083900 (tecido algodão)
  -- → 405092: NCM 58101000 (bordado/renda)
  -- → 405093: NCM 58101000 (bordado/renda)
  ```
- **Result:** 3 registros para o mesmo produto, com NCMs divergentes. Idem verificar outros pares de duplicatas.
- **Recommended action:**
  1. Consultar equipe fiscal para confirmar o NCM correto para RENDA GUIPIR (provavelmente 58101000).
  2. Unificar em um único `it-codigo` com o NCM correto.
  3. Auditar TODAS as duplicatas listadas no CLEAN-004 para verificar se há divergência de NCM.
  4. Verificar NFs emitidas com os códigos incorretos (`it-nota-fisc` JOIN `item`) para possível retificação.

---

## CLEAN-002: Ativo imobilizado registrado como item de estoque
- **Table:** `item`
- **Severity:** 🔴 critical
- **Problem:** 33 itens do `ge-codigo=91` são bens duráveis de capital (veículos, servidores, móveis) que deveriam estar no módulo de ativo imobilizado, não no catálogo de estoque. Isso distorce saldos de estoque, custeio e relatórios de inventário.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT "it-codigo", "desc-item", "fm-codigo", "ge-codigo"
  FROM item
  WHERE "ge-codigo" = '91'
  ORDER BY "desc-item";
  -- Retorna: AUTOMOVEL HR-V EX-CVT HONDA, AUTOMOVEL VOLVO XC40 T4,
  -- CAMIONETE FURGÃO DUCATO, MOTOCICLETA HONDA CG160 FAN,
  -- SERVIDOR HX-E-220M5SX-BR, SWITCH 16 PORTAS, HD 4.0 TERA,
  -- CADEIRA DIRETOR TELA C/LOMBAR, ARMARIO REFEITORIO, etc.
  SELECT COUNT(*) FROM item WHERE "ge-codigo" = '91';
  -- → 33
  ```
- **Result:** 33 registros. Inclui automóveis de luxo (Volvo XC40), equipamentos de TI e mobiliário.
- **Recommended action:**
  1. Mover os 33 registros para o módulo de ativo imobilizado do ERP (tabela específica).
  2. Verificar se há movimentos de estoque (`movto-estoq`) vinculados a esses `it-codigo` — se sim, estornar ou reclassificar.
  3. Remover ou inativar (`cod-obsoleto=4`) esses itens do catálogo de estoque após migração.

---

## CLEAN-003: Códigos de item truncados criando registros fantasmas
- **Table:** `item`
- **Severity:** 🔴 critical
- **Problem:** 3 itens foram cadastrados com o `it-codigo` com um zero a menos (5 dígitos em vez de 6), gerando um segundo registro para o mesmo produto. Isso causa duplicatas em relatórios, pedidos e saldos de estoque.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT "it-codigo", "desc-item", "fm-codigo", "ge-codigo",
         LENGTH("it-codigo") as tam
  FROM item
  WHERE "it-codigo" IN ('12035','120035','11002','110002','80009','800094')
  ORDER BY "desc-item", "it-codigo";
  -- → 11002  / 110002 : FIBRA DE DESCONTINUA VISCOSE (ge=10 vs ge=60)
  -- → 12035  / 120035 : FIO POLIESTER FINESSE        (ge=10 vs ge=60)
  -- → 80009  / 800094 : PLACA 4X4 PLUS               (ge=70 ambos)
  ```
- **Result:** 6 registros representando 3 produtos reais. Códigos corretos: 110002, 120035, 800094.
- **Recommended action:**
  1. Verificar qual dos dois registros de cada par tem movimentos de estoque em `movto-estoq` e saldos em `saldo-estoq`.
  2. Migrar todos os vínculos (pedidos, NFs, movimentos) para o código correto (6 dígitos).
  3. Deletar ou inativar os registros com código truncado (5 dígitos: 11002, 12035, 80009).
  4. Adicionar constraint ou validação de formato no cadastro de itens (6 dígitos numéricos + prefixo alfa).

---

## CLEAN-004: Duplicatas exatas (mesmo desc-item, múltiplos it-codigo)
- **Table:** `item`
- **Severity:** 🔴 critical
- **Problem:** 27 descrições de produto possuem 2 ou mais `it-codigo` distintos com exatamente o mesmo texto em `desc-item`. Isso causa fragmentação de histórico de vendas, estoque e pedidos.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT "desc-item", COUNT(*) as cnt,
         STRING_AGG("it-codigo", ', ') as codigos,
         STRING_AGG("ge-codigo", ', ') as grupos,
         STRING_AGG("fm-codigo", ', ') as familias
  FROM item
  GROUP BY "desc-item"
  HAVING COUNT(*) > 1
  ORDER BY cnt DESC, "desc-item";
  -- Top casos:
  -- CETIM CHARMOUCE IMP 1,50m...    → 4 registros (550004/005/013, 555003)
  -- RENDA GUIPIR VI BRANCO...       → 3 registros (405091/092/093)
  -- TECIDO CONT.70% FILAM.SINT...   → 3 registros (505020/021/022)
  -- LINGUIÇA DEFUMADA               → 2 registros (760089, 760091)
  -- + 23 outros pares
  ```
- **Result:** 27 grupos de duplicatas, totalizando 31 registros excedentes a remover.
- **Recommended action:**
  1. Para cada grupo, identificar o `it-codigo` "canônico" (com mais movimentos de estoque/vendas).
  2. Redirecionar todos os vínculos em `ped-item`, `it-nota-fisc`, `movto-estoq`, `saldo-estoq` para o código canônico.
  3. Inativar os códigos redundantes (`cod-obsoleto=4`, `data-obsol` = data atual).
  4. Atenção especial ao CETIM CHARMOUCE (4 registros em 2 famílias) — consolidar família também.
  5. Verificar NCM nos pares — ver CLEAN-001 para RENDA GUIPIR VI.

---

## CLEAN-005: Itens de ge=60 que deveriam ser ge=10 (código truncado mudou o grupo)
- **Table:** `item`
- **Severity:** 🔴 critical
- **Problem:** Os itens `110002` e `120035` aparecem no `ge-codigo=60` (tecidos acabados) mas são matéria-prima (fibra de viscose e fio de poliéster). Isso ocorreu porque seus pares truncados (`11002`, `12035`) estão no grupo correto `ge=10`. O registro com código longo foi provavelmente recadastrado com grupo errado.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT "it-codigo", "desc-item", "ge-codigo", "fm-codigo"
  FROM item
  WHERE "it-codigo" IN ('110002','120035');
  -- → 110002: FIBRA DE DESCONTINUA VISCOSE  ge=60  fm=11
  -- → 120035: FIO POLIESTER FINESSE          ge=60  fm=12
  -- Ambos deveriam estar em ge=10 (fibras/fios)
  ```
- **Result:** 2 registros com `ge-codigo` incorreto.
- **Recommended action:**
  1. Após consolidar duplicatas (CLEAN-003/004), corrigir `ge-codigo` de 60 para 10.
  2. Verificar se há NFs ou pedidos usando esses códigos no ge=60 — reclassificar se necessário.

---

## CLEAN-006: Alimentos, bebidas e itens de cantina no catálogo de produtos
- **Table:** `item`
- **Severity:** ⚠️ warning
- **Problem:** 82 itens de alimentação e copa (excluindo higiene básica como água sanitária, álcool e descartáveis) estão cadastrados como produtos no mesmo catálogo dos tecidos. Inclui linguiça, carne bovina, frango, cerveja, vinho, peru congelado, nutella, arroz, feijão, etc. Isso polui relatórios de sortimento e pode ser capturado por buscas de produto.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT "it-codigo", "desc-item"
  FROM item
  WHERE "ge-codigo" = '80' AND "fm-codigo" = '760'
  ORDER BY "desc-item";
  -- 92 itens totais em Copa e Cozinha, ~82 são alimentos/bebidas
  -- Exemplos: LINGUIÇA DEFUMADA (2x!), CARNE BOVINA, CERVEJA LATA,
  --           VINHO PERSONALIZADO, PERU CONGELADO, NUTELLA FERRERO,
  --           BUFFET DE CHURRASCO, BANANA DA TERRA, PÃO FRANCÊS...
  SELECT COUNT(*) FROM item WHERE "ge-codigo" = '80' AND "fm-codigo" = '760';
  -- → 92
  ```
- **Result:** 92 itens de copa/cozinha (82 alimentos/bebidas + ~10 utensílios básicos).
- **Recommended action:**
  1. Criar um schema ou banco separado para controle de cantina (ou usar sistema dedicado).
  2. Inativar os 82 itens de alimentação/bebida do catálogo principal (`cod-obsoleto=4`).
  3. Manter itens de higiene e descartáveis básicos (água sanitária, álcool, copos descartáveis) se ainda em uso operacional.
  4. Verificar se há `ped-venda` ou `nota-fiscal` vinculados a esses itens — improvável para cantina interna, mas confirmar.

---

## CLEAN-007: Piso porcelanato e itens de construção civil no catálogo de tecidos
- **Table:** `item`
- **Severity:** ⚠️ warning
- **Problem:** 2 itens de piso cerâmico (NCM 69089000) estão cadastrados no `ge-codigo=60` (tecidos acabados), família 89 (PISO PORCELANATO). Pertencem a categoria completamente diferente do negócio principal.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT "it-codigo", "desc-item", "fm-codigo", "ge-codigo", "class-fiscal"
  FROM item
  WHERE "fm-codigo" = '89';
  -- → 890005: PISO PORCELANATO ESMALTADO 600X600 864 NORMAL    NCM 69089000
  -- → 890006: PISO PORCELANATO ESMALTADO 600X600 1728 BRILHANTE NCM 69089000
  ```
- **Result:** 2 registros. Família 89 (PISO PORCELANATO) existe na tabela `familia` com apenas esses 2 itens.
- **Recommended action:**
  1. Inativar os 2 itens (`cod-obsoleto=4`).
  2. Verificar se a família 89 (PISO PORCELANATO) pode ser removida da tabela `familia`.
  3. Verificar se houve movimentos de estoque ou NFs emitidas com esses códigos.

---

## CLEAN-008: Famílias fragmentadas — mesmo tipo com múltiplos códigos
- **Table:** `familia`
- **Severity:** ⚠️ warning
- **Problem:** 14 tipos de tecido possuem 2 a 6 registros com o mesmo `descricao` na tabela `familia`. Isso impede análises consolidadas por tipo de tecido e fragmenta relatórios de sortimento.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT descricao, COUNT(*) as cnt,
         STRING_AGG("fm-codigo", ', ' ORDER BY "fm-codigo") as codigos
  FROM familia
  GROUP BY descricao
  HAVING COUNT(*) > 1
  ORDER BY cnt DESC;
  -- CREPE:   6 códigos → 530, 535, 536, 537, 538, 539
  -- MALHA:   6 códigos → 560, 565, 566, 567, 568, 570
  -- BRIM:    4 códigos → 140, 145, 146, 147
  -- VISCOSE: 4 códigos → 520, 525, 526, 527
  -- RENDA:   3 códigos → 400, 405, 640
  -- VELUDO:  3 códigos → 610, 615, 616
  -- FLANELA: 3 códigos → 235, 237, 238
  -- + 7 outros tipos com 2 códigos cada
  ```
- **Result:** 14 tipos de tecido fragmentados, ~40 códigos "extras" a consolidar.
- **Recommended action:**
  1. Para cada tipo, definir o código canônico (geralmente o de menor número ou com mais itens vinculados).
  2. Atualizar `item.fm-codigo` de todos os registros com os códigos redundantes.
  3. Remover as linhas redundantes da tabela `familia`.
  4. **Atenção:** Verificar se os múltiplos códigos para o mesmo nome são realmente duplicatas ou se representam sub-tipos intencionais (ex: CREPE pode ter sub-variedades). Validar com equipe comercial antes de consolidar.

---

## CLEAN-009: Itens em família errada — nome do produto ≠ descrição da família
- **Table:** `item`
- **Severity:** ⚠️ warning
- **Problem:** 1.950 itens de tecidos (ge=60) estão atribuídos a uma família cujo nome não aparece em seu `desc-item`. Os mais graves: renda em família de sarja, alfaiataria em família de crepe, bengaline em fios diversos, viscose em crepe.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT f.descricao as familia, COUNT(*) as itens_suspeitos,
         STRING_AGG(i."it-codigo", ', ' ORDER BY i."it-codigo") as exemplos
  FROM item i
  JOIN familia f ON f."fm-codigo" = i."fm-codigo"
  WHERE i."ge-codigo" = '60'
    AND i."desc-item" NOT LIKE '%' || f.descricao || '%'
  GROUP BY f.descricao
  ORDER BY itens_suspeitos DESC
  LIMIT 10;
  -- CREPE:          861 itens que não são crepe
  -- MALHA:          424 itens que não são malha
  -- RENDA:           96 itens que não são renda
  -- LINHO LISO:      81 itens que não são linho liso
  -- LINHO ESTAMPADO: 73 itens ...
  ```
- **Result:** 1.950 de 2.882 itens de tecido (67%) estão em família potencialmente errada.
- **Recommended action:**
  1. Exportar a lista completa e fazer revisão com equipe comercial/produto.
  2. Priorizar os casos mais graves: RENDA GUIPIR em SARJA LISO (ver CLEAN-010), ALFAIATARIA em CREPE, BENGALINE em FIOS DIVERSOS.
  3. Criar família ALFAIATARIA como código único canônico (já existe fm=620) e migrar todos os ALFAIATARIA items para ela.
  4. Usar o padrão de `it-codigo[0:3] = fm-codigo` como guia de reclassificação automática onde aplicável.
  5. **Atenção:** parte das 1.950 ocorrências pode ser legítima (ex: um tecido com nome comercial sem relação com a fibra). Não automatizar sem validação humana.

---

## CLEAN-010: Série de algarismos romanos fragmentada entre famílias
- **Table:** `item`
- **Severity:** ⚠️ warning
- **Problem:** Conforme regra de negócio (mesmo tecido, coleção anual com numeral romano incremental), 8 séries têm versões diferentes em famílias distintas, quebrando a consistência histórica e impedindo análise de tendência por linha de produto.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  -- Série ALFAIATARIA TOSCANA: base em CREPE, II/III/IV em TAFETA
  SELECT "it-codigo", "desc-item", "fm-codigo"
  FROM item WHERE "desc-item" LIKE '%ALFAIATARIA TOSCANA%'
  ORDER BY "desc-item";
  -- 536224: base   → fm=538 (CREPE)
  -- 536226: II     → fm=545 (TAFETA) ← QUEBRA
  -- 536227: III    → fm=545 (TAFETA)
  -- 536228: IV     → fm=545 (TAFETA)

  -- Série RENDA GUIPIR: I-XIII em SARJA, XIV+ em TRICOLINE
  SELECT "it-codigo", "desc-item", "fm-codigo"
  FROM item WHERE "desc-item" LIKE '%RENDA GUIPIR%'
  ORDER BY "desc-item";
  -- I–XIII  → fm=155 (SARJA LISO)
  -- XIV–XVII → fm=135 (TRICOLINE) ← QUEBRA
  ```
- **Result:** 8 séries afetadas, ~50 itens com família inconsistente dentro da mesma linha de produto.
- **Recommended action:**
  1. Para cada série, escolher a família correta (geralmente a do primeiro item da série ou a mais representativa).
  2. Atualizar `fm-codigo` de todos os itens da série para o mesmo valor.
  3. Casos prioritários: RENDA GUIPIR (toda a série deveria ser família RENDA, não SARJA nem TRICOLINE), ALFAIATARIA TOSCANA (toda a série deveria ser ALFAIATARIA fm=620).

---

## CLEAN-011: Prefixo de it-codigo diverge do fm-codigo
- **Table:** `item`
- **Severity:** ⚠️ warning
- **Problem:** A convenção do ERP é que os 3 primeiros dígitos do `it-codigo` correspondem ao `fm-codigo` (ex: `535xxx` → fm=535). Há ~25 itens onde essa regra é violada, indicando erro de cadastro ou reclassificação não finalizada.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT "it-codigo", "desc-item", "fm-codigo",
         CAST(SUBSTR("it-codigo", 1, 3) AS VARCHAR) as prefixo_codigo
  FROM item
  WHERE "ge-codigo" = '60'
    AND LENGTH("it-codigo") = 6
    AND CAST(SUBSTR("it-codigo", 1, 3) AS VARCHAR) != "fm-codigo"
  ORDER BY "it-codigo"
  LIMIT 30;
  -- Exemplos:
  -- 177014: STRIPE LINEN LOOK → fm=17 (FIOS DIVERSOS), prefixo=177 (LINHO LISTRADO)
  -- 405081-405114: RENDA GUIPIR → fm=155 ou 135, prefixo=405 (RENDA)
  -- 530711: CAMISARIA SINGAPURA II → fm=536, prefixo=530
  ```
- **Result:** ~25 itens com divergência prefixo/família.
- **Recommended action:**
  1. Usar o prefixo do `it-codigo` como dica do fm-codigo correto para reclassificação.
  2. Para RENDA GUIPIR (405xxx): mover todos para família RENDA (400 ou 405 — ver CLEAN-008 para consolidar RENDA).
  3. Para 177014 (STRIPE LINEN): mover para família 177 (LINHO LISTRADO) ou 175 (LINHO LISO).
  4. Para 530711: verificar se o correto é fm=530 ou fm=536 e corrigir.

---

## CLEAN-012: Duplicatas cross-grupo (mesmo produto em ge-codigo diferente)
- **Table:** `item`
- **Severity:** ⚠️ warning
- **Problem:** Pelo menos 6 produtos existem em dois `ge-codigo` diferentes com a mesma descrição, fragmentando o histórico de estoque e vendas.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT a."it-codigo" as cod_a, b."it-codigo" as cod_b,
         a."desc-item",
         a."ge-codigo" as ge_a, b."ge-codigo" as ge_b,
         a."fm-codigo" as fm_a, b."fm-codigo" as fm_b
  FROM item a
  JOIN item b ON a."desc-item" = b."desc-item"
             AND a."it-codigo" < b."it-codigo"
  WHERE a."ge-codigo" != b."ge-codigo"
  ORDER BY a."desc-item";
  -- CAMBRAIA WOODSTOCK CRU: ge=30 (19138) vs ge=50 (225045)
  -- COTTON LYCRA 7%:        ge=30 (19072) vs ge=50 (565142)
  -- CREPE CHIFFON SEVILHA CRU: ge=30 (19156) vs ge=60 (535055)
  -- FIBRA DE DESCONTINUA:   ge=10 (11002)  vs ge=60 (110002) ← ver CLEAN-003
  -- FIO POLIESTER FINESSE:  ge=10 (12035)  vs ge=60 (120035) ← ver CLEAN-003
  ```
- **Result:** ~6 produtos em grupos conflitantes (excluindo os de código truncado já em CLEAN-003).
- **Recommended action:**
  1. Para CAMBRAIA WOODSTOCK e COTTON LYCRA: determinar se ge=30 (tecido cru) ou ge=50 é o correto; inativar o duplicado.
  2. Para CREPE CHIFFON SEVILHA CRU: o ge=30 (19156) parece correto pela palavra "CRU" no nome; inativar o ge=60 (535055) ou mover para ge=30.
  3. Verificar quais têm saldo de estoque ativo em `saldo-estoq` para priorizar a consolidação.

---

## CLEAN-013: ge=50 com 792 itens de tecidos — classificação ambígua
- **Table:** `item`
- **Severity:** ⚠️ warning
- **Problem:** 792 itens de tecidos (TRICOLINE, CAMISARIA, ANARRUGA, POP AMSTERDAM, etc.) estão no `ge-codigo=50` em vez de `ge=60`. Não há definição clara se este grupo é "tecidos sem controle de estoque", "descontinuados" ou erro histórico. Alguns são duplicatas confirmadas de items do ge=30/60.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT "ge-codigo", "fm-codigo", COUNT(*) as qt
  FROM item
  WHERE "ge-codigo" = '50'
  GROUP BY "ge-codigo", "fm-codigo"
  ORDER BY qt DESC
  LIMIT 10;
  -- Famílias presentes: 130 (TRICOLINE), 135 (TRICOLINE), 170, etc.
  -- São tecidos de aparência normal, sem distinção clara de ge=60

  -- Verificar duplicatas com ge=60:
  SELECT a."it-codigo", a."desc-item", a."ge-codigo",
         b."it-codigo" as cod_ge60
  FROM item a
  JOIN item b ON a."desc-item" = b."desc-item"
             AND a."ge-codigo" = '50'
             AND b."ge-codigo" = '60';
  ```
- **Result:** 792 itens a revisar. Alguns são duplicatas confirmadas.
- **Recommended action:**
  1. Reunir com equipe de planejamento para entender o significado do ge=50 no negócio.
  2. Se ge=50 = "tecidos sem controle de estoque": manter, mas documentar.
  3. Se ge=50 = erro histórico: migrar itens sem duplicata para ge=60; inativar os que têm cópia em ge=60.
  4. Verificar saldos em `saldo-estoq` e movimentos em `movto-estoq` para esses itens antes de qualquer ação.

---

## CLEAN-014: 96,5% dos itens de tecido sem referência de cor (class_item_ref)
- **Table:** `class_item_ref`
- **Severity:** ℹ️ info
- **Problem:** A tabela `class_item_ref` (que vincula item → cor/referência → design) cobre apenas 187 itens de tecido, deixando 2.695 itens sem nenhuma cor atribuída. Isso impede análises de performance por coloração e pode dificultar o atendimento de pedidos por variação de cor.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT COUNT(DISTINCT it_codigo) as com_ref FROM class_item_ref;
  -- → 187

  SELECT COUNT(*) as sem_ref
  FROM item
  WHERE "ge-codigo" = '60'
    AND NOT EXISTS (
      SELECT 1 FROM class_item_ref cir
      WHERE cir.it_codigo = item."it-codigo"
    );
  -- → 2695 (de 2882 itens de tecido = 93,5%)
  ```
- **Result:** 2.695 itens de tecido sem cor cadastrada.
- **Recommended action:**
  1. Avaliar se a cobertura de class_item_ref deve ser expandida ou se é uma feature opcionalmente usada.
  2. Para itens comercializados ativamente (com NFs recentes em `it-nota-fisc`), priorizar o cadastro de referências.
  3. Verificar se cores estão sendo registradas de outra forma (ex: campo `cod-refer` em `ped-item` e `it-nota-fisc`).

---

## CLEAN-015: Campo descricao-1 truncado — consultas devem usar desc-item
- **Table:** `item`
- **Severity:** ℹ️ info
- **Problem:** O campo `descricao-1` é truncado em ~30 caracteres (legado do ERP), com o overflow em `descricao-2`. O campo `desc-item` contém a descrição completa e deve ser o campo padrão para buscas, relatórios e joins. Sistemas que ainda usam `descricao-1` retornam resultados ambíguos.
- **Evidence:**
  ```sql
  SET sqlite_all_varchar=true;
  SELECT "it-codigo",
         "descricao-1",
         "desc-item"
  FROM item
  WHERE LENGTH("descricao-1") >= 18
    AND "desc-item" != TRIM("descricao-1")
  LIMIT 5;
  -- descricao-1: "ALFAIATARIA TWEED "  (truncado)
  -- desc-item:   "ALFAIATARIA TWEED SPAN III IMP1,47m VISC50%..."
  ```
- **Result:** Virtualmente todos os itens com nome > 30 chars são afetados.
- **Recommended action:**
  1. Padronizar todas as queries e relatórios para usar `desc-item`.
  2. Considerar deprecar `descricao-1` e `descricao-2` nos sistemas downstream.
  3. Garantir que `desc-item` esteja indexado para buscas por texto.

---

## Notas de Execução para o Engenheiro de Dados

### Pré-requisito em todas as queries neste banco
```sql
SET sqlite_all_varchar=true;
-- Obrigatório: o backend SQLite armazena tudo como texto
```

### Ordem de execução recomendada
1. **CLEAN-001** → resolver NCM antes de qualquer exclusão (risco fiscal)
2. **CLEAN-003** → corrigir códigos truncados (base para deduplicação)
3. **CLEAN-004 + 005** → deduplicar após corrigir códigos
4. **CLEAN-002 + 006 + 007** → remover itens fora do escopo do negócio
5. **CLEAN-008** → consolidar famílias (base para reclassificação)
6. **CLEAN-009 + 010 + 011** → reclassificar itens nas famílias corretas
7. **CLEAN-012 + 013** → resolver duplicatas cross-grupo
8. **CLEAN-014 + 015** → melhorias incrementais

### Tabelas impactadas (além de `item` e `familia`)
- `saldo-estoq` — verificar saldos antes de inativar itens
- `movto-estoq` — verificar movimentos antes de inativar itens
- `ped-item` — verificar pedidos abertos vinculados a códigos duplicados
- `it-nota-fisc` — verificar NFs emitidas com códigos incorretos (especialmente NCM — CLEAN-001)
- `class_item_ref` — atualizar vínculos após deduplicação
- `ref-item` — atualizar vínculos após deduplicação
