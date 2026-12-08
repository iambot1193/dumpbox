# dumpbox

Notas soltas → IA cataloga. Servidor no PC (FastAPI+SQLite+Ollama qwen2.5:7b) com PWA em `web/`, acesso via Tailscale; Telegram p/ lembretes (fase 3). App Kotlin foi descartado (opcional no futuro). Detalhes: `docs/arquitetura.md`. Não reler `docs/planejamento.md` salvo necessidade.

## Comandos
- Testes: `python tests/test_rules.py`, `PYTHONUTF8=1 python tests/test_api.py` (API sem Ollama) e `PYTHONUTF8=1 python tests/test_canais.py` (bots, lembretes, busca; sem rede). Tela: `python tests/ui_browser.py` e `python tests/ui_local.py` (modo celular) (Playwright + Chrome; aqui o pacote está em `DUMPBOX_PW_PATH=D:\dev\_mockup_profile\pw`)
- Pastas = tabela `pasta` (slug = `item.contexto`), cache `db.PASTAS`; nunca fixar a lista no código. Enum do JSON Schema montado por chamada.
- Backup do banco real: API de backup do SQLite (cópia simples do .db perde o que está no -wal).
- Banco REAL do usuário: `D:\dumpbox` (via `.\iniciar.ps1`, `DUMPBOX_HOME`), backup diário em `D:\dumpbox\backups`. Dev/testes: `data/private/` (`python run.py`). Nunca testar nem limpar dados no banco real sem pedir.
- Senha (1x): pela tela no 1º acesso, ou `PYTHONPATH=backend python -m dumpbox.setup` → `<home>/config.env`.
- Exe: `.\build.ps1` → `dist\dumpbox.exe` (PyInstaller; entrada `run.py` → `launcher.py`). 1º uso: tela cria senha (só do PC local) e `ollama_mgr.py` baixa Ollama portátil + modelo por RAM. Release automática: `.github/workflows/release.yml` (tag `v*`).
- Cuidado: caminhos com `\\` passados por heredoc/python -c chegam colapsados; escreva texto com barras invertidas via Write/Edit.
- Modo celular: `web/local.js` responde /api/* no localStorage quando em *.github.io ou `?local=1`; publicado por `.github/workflows/pages.yml`. Conectado (`dumpbox.pc` no localStorage): rotas vão ao PC com Bearer (token devolvido no /api/login), CORS só p/ `DUMPBOX_ORIGENS`. Cópia PC→celular: `python -m dumpbox.exportar` (só leitura) → Importar cópia; itens com `origem:"pc"` nunca sobem de volta. Regras de prazo copiadas de `rules.py`: mudou uma, mude a outra (`ui_local.py` compara). Prazo ISO (calendário/colar) validado por `chat.data_iso` e `dataIso()` em local.js; "limpar" tira o prazo.
- Exportar feitos (⋯ mais): data = `feito_em`, que vem do diário (`db.FEITO_EM`) no PC e é gravada no item em local.js; período em `periodo()` (app.js), semana de segunda a domingo.
- Nova tarefa/Editar: `novaTarefa` (app.js), botões via `chips()` antes do título, CSS `.dlg.tarefa`; altura/posição por `encaixaDlg` (não só CSS). Lembrete: 3 estados na tela, minutos no banco.
- Pages: push em `web/**` publica; conferir `gh run list --workflow=pages.yml` e o SHA em `/versao.js` (gerado no workflow; no repo fica `dev`) antes de dizer que está no ar. Mudou `web/`: subir `V` em `sw.js` e rodar os dois testes de tela.
- Copiar/colar cards: formato texto em `cardsEmTexto`/`textoEmCards` (app.js); mudou um, mude o outro. Testes: ui_browser já põe `dumpbox.tour=1` (tutorial não abre).
- Chat (`chat.py`): ações aplicadas na hora, só sobre item citado no pedido, sempre reversíveis (diário `alteracao`). Apagar de vez só pela Lixeira, nunca pela IA.
- Bots (`canais/`): Telegram por long polling, WhatsApp por webhook `/api/canais/whatsapp` (segredo/HMAC, não o login); os dois só chamam `canais/base.tratar`. Lembretes: `lembretes.py`, worker 1x/min; trigger `reaviso` zera `item.avisado_em` quando prazo/lembrete muda. Planos: `docs/extras/`.
- Busca do chat (RAG): `busca.py`, tabela `embedding`, modelo `paraphrase-multilingual`; medir com `PYTHONUTF8=1 python eval/run_eval_rag.py --chat`. Ollama sempre em `127.0.0.1` (localhost = +2 s no Windows).
- Avaliar: `python eval/run_eval.py qwen2.5:1.5b` (precisa Ollama: `$env:OLLAMA_MODELS="D:\Ollama\models"; D:\Ollama\ollama.exe serve`)
- Schema: `PYTHONUTF8=1 PYTHONPATH=backend python -m dumpbox.schema > schema/saida_ia.schema.json`

## Regras
- Servidor (SQLite) é a fonte da verdade; navegador guarda fila de capturas, cópia da lista e fila de alterações (`POST /api/sync`, mais recente vence por campo). Exceção: modo celular (Pages) guarda tudo no aparelho até existir o envio ao PC.
- Datas e prioridade por regra (`rules.py`), nunca pela IA.
- Repo público: nada em `data/private/`, `.env`, `.gguf`.
- Arquivos pesados em D:, nunca no C:.
- Saída curta: `pytest -q`, `head`, sem despejar logs.
- Testes com o exe: encerrar SÓ pelo PID que iniciei (nunca `Get-Process dumpbox | Stop-Process`): pode matar a instância do usuário.
- Exe = entregável do cliente: rodar `build.ps1` só em versão final (1.0, 2.0...). No dia a dia use `python run.py`.
