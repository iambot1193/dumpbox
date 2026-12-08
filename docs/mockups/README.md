# Mockups da tela

Gerados como HTML estático e renderizados em PNG (1800x1050: desktop à esquerda, celular à direita), com dados inventados.

| arquivo | ideia |
|---|---|
| `opcao-a` | quadro de colunas por pasta (kanban) |
| `opcao-b` | barra lateral de pastas + grade; prioridade define o tamanho do card |
| `opcao-d` | evolução da A: 7 colunas, ações na base do card |
| `opcao-e` | evolução da B: grade onde o urgente pesa mais |
| `opcao-f` | híbrido: lateral da B + colunas da A escolhidas pelo usuário |
| `opcao-g` | híbrido: alterna Quadro e Pasta na mesma tela |
| **`opcao-b2`** | **escolhida**: a B corrigida (Hoje, Lixeira com Restaurar, Revisar como pasta, captura em várias linhas, "Mover para…", laranja só em alta). `opcao-b2.html#2` = telas Hoje e Lixeira |
| `nova-tarefa-modelo2` | janela Nova tarefa no visual escuro, com chips de tipo, prazo e criticidade e botão de lembrete em 3 estados. **Implementado** em `novaTarefa` (app.js) em 08/12/2026, com pasta, check-list e repetir a mais |

A tela implementada (`web/`) partiu da B2 e ganhou depois: grade livre com tamanho por card, 4 níveis de criticidade, seleção múltipla, criação manual e pastas do usuário.
