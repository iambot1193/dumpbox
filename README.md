# dumpbox

Despeje texto solto (ou o print de uma lista), a IA cataloga. Notas viram itens com tipo, pasta, prazo e criticidade. Roda 100% local (Ollama no PC), sem nuvem.

![Tela do dumpbox: Hoje, foto de lista anexada, pastas com grade livre, arraste, seleção e assistente](docs/img/demo.gif)

> Status: classificador com avaliação (150 casos), **API + PWA com login**, editor inteligente, pastas com grade livre, **foto de lista virando itens**, celular offline com sync, **bots do Telegram e do WhatsApp** e **busca nas notas (RAG local)** prontos. **[Demo clicável](https://iambot1193.github.io/dumpbox/?demo=1)** (dados de exemplo, sem IA, nada sai do navegador). Dados das imagens: sintéticos.

**Destaques técnicos**
- **LLM local com saída validada:** JSON Schema gerado do Pydantic a cada chamada (enum com as pastas que existem agora), retry e nota que nunca se perde.
- **A IA não calcula datas:** o modelo copia o trecho ("sexta 14h") e um parser determinístico em pt-BR resolve; prazo 99% no benchmark.
- **Ações da IA reversíveis:** conjunto fechado, validadas no servidor, item precisa ser citado, tudo num diário com Desfazer; texto de nota tratado como não confiável (prompt injection).
- **Visão:** print de checklist → `qwen2.5vl:3b` lê linhas e marcas → o que já existe é fechado, o resto vira item. Avaliado em checklists gerados por script.
- **Avaliação reproduzível:** harness de texto e de visão com dataset público sintético; decisões de prompt medidas (tabelas abaixo).
- **RAG local medido:** busca híbrida (embedding `paraphrase-multilingual` no SQLite + palavras exatas), recall@5 100% e recusa "não achei" 3/3 sem id inventado.
- **Um núcleo, vários canais:** Telegram (long polling, sem expor o PC) e WhatsApp (Evolution ou Cloud API com HMAC; recebimento testado com a API oficial da Meta) chamam o mesmo `canais/base.tratar`; lembretes chegam com o app fechado.
- **Exe para PC sem nada instalado:** baixa Ollama portátil e o modelo certo pela RAM; CI gera o exe em tags.

## Como funciona

```mermaid
flowchart LR
  subgraph Navegador["PWA (PC ou celular)"]
    UI[Tela] --> Fila[(fila offline<br/>localStorage)]
  end
  Fila -- "POST /api/capturas<br/>(UUID, idempotente)" --> API[FastAPI]
  API --> DB[(SQLite WAL)]
  DB --> W[worker]
  W -- "texto" --> CL[classificador<br/>qwen2.5:7b + JSON Schema]
  W -- "instrução" --> ED[editor<br/>ações validadas + diário]
  W -- "foto" --> VI[visão<br/>qwen2.5vl:3b]
  VI --> CL
  CL --> R[rules.py<br/>datas e prioridade]
  R --> DB
  ED --> DB
  TG[Telegram<br/>long polling] --> B[canais/base]
  ZAP[WhatsApp<br/>webhook] --> B
  B -- "nota" --> DB
  B -- "? pergunta" --> CH[chat<br/>busca híbrida + ações validadas]
  CH --> DB
  W -- "1x/min" --> LB[lembretes] --> TG & ZAP
```

| Hoje e pastas | Assistente com Desfazer | Celular |
|---|---|---|
| ![Vista Hoje](docs/img/hoje.png) | ![Assistente aplicando mudança](docs/img/ia.png) | ![Tela no celular](docs/img/celular.png) |

- **Tudo roda no seu PC** (Ollama + FastAPI + SQLite). O celular só abre a PWA, com login próprio.
- **Offline-first no navegador:** notas ficam numa fila local com UUID e são enviadas quando o servidor volta (idempotente). Sem o PC, o app mostra a última cópia dos cards e guarda as edições numa fila; ao voltar, `POST /api/sync` aplica **por campo, o mais recente vence** (id repetido ignorado, relógio do celular corrigido).
- **Nunca perde nota:** se a IA falha, a captura fica em "Revisar" com o texto original.
- **A IA não calcula datas.** O modelo copia o trecho (`prazo_texto`); um parser determinístico em pt-BR resolve a data e a prioridade.
- Saída do modelo forçada por JSON Schema (gerado do Pydantic, com o enum das pastas que existem no momento).

### A caixa de notas é um editor, não só um separador
- Linhas comuns viram itens novos; linhas que são instrução ("mover X para estudos", "excluir os duplicados") **são executadas** sobre os itens existentes.
- Pedidos em massa ("separar melhor tudo que está em trabalho") fazem a IA revisar a pasta de cada item daquele escopo.
- **Aprende com você:** cada item que muda de pasta (arraste, menu, instrução) vira exemplo no prompt das próximas notas.
- Colagem do WhatsApp: o cabeçalho `[hora, data] Nome:` sai do texto e "amanhã"/"sex" contam a partir da data da mensagem.
- Tudo o que a IA muda vai para um diário e tem **Desfazer**; "excluir" manda para a Lixeira.

### A tela
- **Pastas** na lateral (no celular, um trilho): crie e apague as suas; a IA passa a usar a pasta nova na hora. Mais **Hoje** (atrasados e prazos do dia de todas as pastas), **Revisar** e **Lixeira** (Restaurar / Apagar de vez com confirmação).
- **Grade livre** dentro da pasta: solte o card em qualquer célula e aumente pelo canto, com prévia do tamanho; nada se sobrepõe.
- **Criticidade** em 4 níveis (crítica, alta, média, baixa) e filtro por nível. A regra sugere pelo prazo; o que você marca à mão não é recalculado.
- **Seleção múltipla:** clique, Ctrl+clique, Shift+clique, Shift+arrastar por cima dos cards, laço arrastando no vazio, Ctrl+A; ações em lote com um Desfazer. No celular, botão "Selecionar".
- **Foto ou print de lista** (botão de câmera ou Ctrl+V): fica anexada como miniatura para você escrever instruções; linhas marcadas fecham itens que já existem, o resto vira item.
- **Lembretes:** por tarefa (na hora do prazo ou 1 dia antes), lembrete diário num horário com a lista do dia e bipe; avisa com o app aberto ou em 2º plano.
- **Conectar celular por QR:** ⋯ mais → Conectar celular liga o `tailscale serve` e mostra o QR; no celular só falta a senha.
- **Pelo Telegram/WhatsApp:** texto vira nota, `? pedido` fala com a IA, `/hoje` e `/desfazer`; lembretes chegam com o app fechado. Ligar: `PYTHONPATH=backend python -m dumpbox.canais.telegram` ([detalhes](docs/extras/)).
- **+ Nova** cria tarefa à mão, sem IA: primeiro tipo, prazo, criticidade e lembrete em botões, depois o texto. **Janela flutuante da IA** para perguntar e pedir mudanças (aplica na hora, com Desfazer; nunca apaga de vez).

Os mockups que guiaram a tela estão em [`docs/mockups/`](docs/mockups/) (a escolhida foi a B2).

## Requisitos

**PC (onde o dumpbox roda)**
- Windows 10 ou 11, 64 bits, para o `dumpbox.exe`. Outros sistemas: só pela instalação para desenvolvedores.
- RAM: com 16 GB ou mais, usa `qwen2.5:7b`; com menos, usa `qwen2.5:1.5b` (mais leve, bem menos preciso).
- Disco: ~10 GB livres no disco dos dados (`%LOCALAPPDATA%`, normalmente o C:) para o Ollama e os modelos.
- Internet só no primeiro uso (download do Ollama e dos modelos). Depois, funciona sem internet.
- O exe não é assinado: o Windows SmartScreen pede confirmação na primeira vez.
- A janela do dumpbox precisa ficar aberta enquanto você usa (no PC ou no celular).

**Celular (opcional)**
- Sem o PC: abra [iambot1193.github.io/dumpbox](https://iambot1193.github.io/dumpbox/) e use "Adicionar à tela inicial". É o **modo celular**: as notas ficam só no aparelho, sem IA (sem chat e sem foto de lista); para trazer uma cópia do PC, rode `python -m dumpbox.exportar` (com `PYTHONPATH=backend`), mande o `.json` para o celular e toque no aviso do topo → Importar cópia. Para levar ao PC, toque no aviso do topo → Conectar, informe o endereço do Tailscale do PC (`https://<pc>.ts.net`) e a senha: as notas sobem e o app passa a usar o PC (com IA). Abaixo, o que o PC precisa.
- Navegador atual: Chrome no Android ou Safari no iPhone.
- O PC precisa estar ligado com o dumpbox aberto. Sem o PC, o celular só guarda notas novas numa fila e as envia quando o PC voltar.
- [Tailscale](https://tailscale.com) instalado e logado na mesma conta no PC e no celular, e `tailscale serve --bg 8000` no PC (use a porta mostrada na janela do dumpbox). Isso dá HTTPS, necessário para instalar como app na tela inicial.
- Atalho: no PC, **⋯ mais → Conectar celular** liga o `tailscale serve` sozinho e mostra um QR. A câmera do celular abre o app já apontando para o PC; só falta a senha. Conectado, a lateral mostra "● PC: <nome>".
- O `dumpbox.exe` só aceita conexões do próprio PC, então "mesma rede Wi-Fi" sem Tailscale só funciona na instalação para desenvolvedores (`--host 0.0.0.0`).

## Usar (Windows, sem instalar nada)

1. Baixe o `dumpbox.exe` em [Releases](../../releases) e dê duplo clique.
2. Se o Windows mostrar "O Windows protegeu seu PC" (o exe não é assinado): **Mais informações → Executar assim mesmo**.
3. O navegador abre sozinho. Crie uma senha e pronto.
4. Na **primeira vez** o app baixa o motor de IA (Ollama) e o modelo, com barra de progresso na tela. Precisa de ~10 GB livres e internet. Enquanto isso você já pode guardar notas; elas são classificadas quando a IA ficar pronta.

- **Modelo escolhido pela RAM:** 16 GB ou mais usa `qwen2.5:7b`; menos que isso usa `qwen2.5:1.5b` (mais leve, bem menos preciso; veja o benchmark).
- **Dados:** `%LOCALAPPDATA%\dumpbox` (banco, senha e modelos). Para desinstalar, apague essa pasta e o exe.
- Mantenha a janela do dumpbox aberta enquanto usa; fechar encerra o app.
- Tudo roda local: nenhuma nota sai do seu PC.

## Instalação para desenvolvedores (qualquer SO)

```bash
pip install -r requirements.txt
ollama pull qwen2.5:7b                      # PC fraco: qwen2.5:1.5b (menos preciso, ver benchmark)
python run.py          # sobe o servidor, abre o navegador e prepara Ollama + modelo sozinho
# ou, com Ollama já instalado: python -m uvicorn dumpbox.api:app --app-dir backend
.\build.ps1            # gera dist\dumpbox.exe (Windows)
```

No Windows, `iniciar.ps1` sobe o Ollama e o servidor juntos com o banco de uso real em `DUMPBOX_HOME` (padrão `D:\dumpbox`; ajuste `OLLAMA_EXE`/`OLLAMA_MODELS` se não for o caminho padrão). `python run.py` e os testes usam `data/private/`.

### Acessar de outro aparelho (opcional)
O projeto não depende de nenhum serviço de rede. Escolha o que preferir:
- **Mesma rede Wi-Fi:** `--host 0.0.0.0` e abra `http://<ip-do-pc>:8000` (HTTP, só em rede confiável).
- **Fora de casa:** VPN privada como [Tailscale](https://tailscale.com) (`tailscale serve --bg 8000` dá HTTPS) ou um túnel como Cloudflare Tunnel. Com HTTPS, defina `DUMPBOX_COOKIE_SECURE=1`.
- Nunca exponha a porta direto na internet (port-forward): o login é de usuário único e simples.

## Testes

```bash
python tests/test_rules.py                 # regras de data e prioridade
python tests/test_api.py                   # API, editor, pastas, lixeira (Ollama trocado por um falso)
python tests/test_canais.py                # bots Telegram/WhatsApp, lembretes e busca (sem rede)
pip install playwright && python tests/ui_browser.py   # tela real no Chrome, PC e celular (banco temporário)
```

## Avaliação

```bash
ollama pull qwen2.5:7b
python eval/run_eval.py qwen2.5:7b            # dataset sintético público
python eval/run_eval.py qwen2.5:7b data/private/casos.jsonl   # suas notas reais (não vai pro git)
```

Métricas: JSON válido, acerto do nº de itens (split), tipo, contexto, prazo, latência p50.

### Resultados (texto)

| modelo | json válido | split | tipo | contexto | prazo | p50 |
|---|---|---|---|---|---|---|
| qwen2.5:1.5b, prompt v1 | 100% | 93% | 73% | 29% | 80%* | 2,7 s |
| qwen2.5:1.5b, prompt v2 | 100% | 93% | 53% | 73% | 87% | 2,4 s |
| qwen2.5:7b, prompt v2 | 100% | 98% | 96% | 89% | 98% | 3,2 s |
| qwen2.5:7b, prompt v2 atual (46 casos) | 100% | 98% | 96% | 87% | 98% | 3,2 s |
| **qwen2.5:7b, v2 + regras de prazo (150 casos)** | 100% | 99% | 97% | 91% | 99% | 3,2 s |

Casos sintéticos (46 até a v2; 150 desde as regras de prazo, com 3 datas-base, notas com data que não é prazo e listas de 2-3 itens), CPU (sem GPU), p50 por nota. Regras de prazo: item único cujo trecho não vira data é lido da nota inteira (o modelo corta "dia 4" em "4"), e `nota` nunca tem prazo. *v1 medido antes de corrigir o parser de datas. Prompt v2 = definições fechadas + 3 exemplos fixos; "atual" = v2 com estudos ampliado (faculdade, AVA, artigo, TCC), um caso de diferença em contexto. Na prática o contexto melhora com os exemplos aprendidos do usuário, que o benchmark não usa.

### Foto de lista (visão)

`qwen2.5vl:3b` transcreve e marca o que está feito; o classificador de texto cataloga. 24 checklists sintéticos (`python eval/gera_imagens.py`, depois `python eval/run_eval_visao.py`):

| modelo | itens achados | inventados | marcado certo | caixa ✓ | caixa X | riscado | p50 |
|---|---|---|---|---|---|---|---|
| qwen2.5vl:3b | 100% | 1 | 89% | 100% | 92% | 76% | 9,6 s |

Com JSON Schema o 3B devolvia lista vazia; o protocolo é texto (`item => marcada/vazia`). Texto riscado é o ponto fraco. Se o modelo marcar a lista inteira, nada é fechado sozinho.

### Perguntar às notas (busca do chat)

`PYTHONUTF8=1 python eval/run_eval_rag.py --chat`: banco inventado de 40 itens, 22 perguntas com resposta e 3 sem resposta.

| embedding | recall@5 | busca p50 | recusa correta | ids inventados | chat p50 |
|---|---|---|---|---|---|
| nomic-embed-text | 73% | 33 ms | - | - | - |
| **paraphrase-multilingual** | **100%** | 33 ms | 3/3 | 0 | ~2 s |

O nomic é treinado quase só em inglês; o multilíngue acerta sinônimos em português ("veículo" → carro, "coração" → cardiologista).

## Estrutura

```
backend/dumpbox/   api.py (FastAPI), db.py (SQLite, pastas, lixeira), classifier.py (Ollama), editor.py (instruções),
                   chat.py (ações + diário/Desfazer), busca.py (RAG), lembretes.py, rules.py (datas/prioridade),
                   schema.py (contrato), ollama_mgr.py, canais/ (base, telegram, whatsapp)
web/               PWA: index.html, app.js, sw.js, fonts/ (Barlow, OFL)
tests/             test_rules.py, test_api.py, ui_browser.py
eval/              harness de avaliação (texto e visão) e gerador de checklists sintéticos
data/public/       casos sintéticos e imagens de checklist geradas
data/private/      notas reais (gitignored)
docs/              arquitetura, decisões e mockups
```

## Documentação

- [`docs/uso.md`](docs/uso.md): guia de uso da tela (anotar, instruções, pastas, seleção, IA, celular)
- [`docs/api.md`](docs/api.md): referência da API HTTP
- [`docs/desenvolvimento.md`](docs/desenvolvimento.md): rodar, variáveis de ambiente, testes, eval, backup, release
- [`docs/arquitetura.md`](docs/arquitetura.md): decisões atuais (PWA, exe, editor, tela, IA), modelo de dados, fases
- [`docs/planejamento.md`](docs/planejamento.md): ideia, decisões, revisão crítica
- [`docs/visao-imagem.md`](docs/visao-imagem.md): entrada por imagem (checklist)
- [`docs/ambiente.md`](docs/ambiente.md): o que já está baixado e o que falta instalar
- [`docs/extras/`](docs/extras/): bots do Telegram e do WhatsApp, busca nas notas (planos e como ligar)

## Privacidade

Repo público: nenhuma nota real. `data/private/`, `.env` e modelos `.gguf` ficam no `.gitignore`; testes e mockups usam dados inventados. Pesos dos modelos têm licença própria (ex.: Qwen2.5-1.5B é Apache 2.0; Qwen2.5-VL-3B usa a Qwen Research License); não são redistribuídos aqui. A fonte Barlow vai junto em `web/fonts/` sob a SIL Open Font License.

## Licença

[MIT](LICENSE).
