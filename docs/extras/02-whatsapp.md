# Extra 2: WhatsApp

> **Implementado** (`canais/whatsapp.py`, webhook `POST /api/canais/whatsapp`, testes em `tests/test_canais.py`).
> Ligar no `config.env`: `DUMPBOX_ZAP=evolution` (ou `cloud`), `DUMPBOX_ZAP_PERMITIDOS=5511...`, e
> - Evolution: `DUMPBOX_ZAP_CHAVE`, `DUMPBOX_ZAP_SEGREDO`, `DUMPBOX_ZAP_URL` (padrão `http://127.0.0.1:8080`),
>   `DUMPBOX_ZAP_INSTANCIA` (padrão `dumpbox`). Subir com `extras/evolution/docker-compose.yml`, parear pelo QR
>   do painel da Evolution. O segredo vai na URL do webhook (`?s=`), porque o webhook global não manda header próprio.
>   Como o container chama o PC por `host.docker.internal`, o dumpbox precisa escutar nesse endereço
>   (`--host 0.0.0.0` e firewall só para a rede do Docker), já que no `127.0.0.1` o Docker não chega.
> - Cloud API: `DUMPBOX_ZAP_TOKEN`, `DUMPBOX_ZAP_TELEFONE_ID`, `DUMPBOX_ZAP_APP_SECRET`, `DUMPBOX_ZAP_VERIFICAR`.
>   Lembrete fora da janela de 24 h precisa de template aprovado (não feito).
> Lembretes vão para todos os bots ligados (worker, 1x por minuto).

## Teste real com a Cloud API (26/11/2026)

Número de teste grátis da Meta, app em modo desenvolvimento e o PC exposto só durante o teste (`tailscale funnel --bg 8000`).

| Etapa | Resultado |
|-------|-----------|
| Verificação do webhook (`GET hub.challenge`) | ✅ 200 |
| Mensagem do celular chega ao dumpbox (`POST` com HMAC válido) | ✅ |
| Nota vira captura `origem=whatsapp`, a IA cataloga | ✅ "comprar pão amanhã" virou compra com prazo |
| Resposta `anotado ✓` volta ao celular | ⏳ a Meta aceita o envio (200), mas recusa a entrega com `131031 Business Account locked` até o perfil da empresa ficar completo |

O que o teste ensinou (e já está no código ou aqui):

- **Inscrever o app na conta do WhatsApp:** configurar o webhook no painel não basta. Sem
  `POST /{WABA_ID}/subscribed_apps`, nenhuma mensagem real chega (só o botão "Teste" do painel).
- **9º dígito do Brasil:** a Meta manda o remetente sem o 9 (`55 DD 8xxx-xxxx`) e só aceita resposta
  para o número como foi cadastrado na lista de teste, com o 9 (senão dá `#131030 not in allowed list`).
  `whatsapp._br` aceita os dois formatos, e a resposta vai no formato de `DUMPBOX_ZAP_PERMITIDOS`.
- **Envio com 200 não quer dizer entregue:** a falha chega depois, num webhook de `statuses`. O
  servidor imprime `whatsapp: resposta não entregue (código: motivo)`. O diagnóstico completo está em
  `GET /{WABA_ID}?fields=health_status`.
- **Versão da Graph API:** `v27.0`, a que o painel mostra (a `v20.0` saiu de linha).
- **Ollama errado na porta:** um `ollama serve` aberto sem `OLLAMA_MODELS` ocupa a 11434 sem o qwen2.5,
  e as notas falham com 404. O `iniciar.ps1` agora avisa.

Falta para fechar (só do lado da conta Meta, nada no código):

1. Completar o perfil da empresa em business.facebook.com/settings → Informações da empresa:
   nome legal, país e site (erro `131000` no `health_status`). É o que destrava o `131031`.
2. Conferir `health_status` de novo e mandar uma nota: a resposta tem que chegar.
3. Prints da conversa para o README.
4. Opcional: forma de pagamento (`141006`), só para lembretes fora da janela de 24 h, junto com o template.
5. Depois do teste, `tailscale funnel --https=443 off` e em seguida `tailscale serve --bg 8000` (o off apaga também o acesso do celular pela tailnet). O Funnel deixa a tela de login aberta para a internet, então fica desligado fora do teste.

## Plano para fechar (portfólio, 26/11/2026)

Vale terminar: bot de WhatsApp é pedido comum de freelance, o código já está pronto e falta
só a prova real da resposta. Hoje o README só mostra teste com mock.

1. **Perfil Business, até 30 min:** seguir os passos 1-3 acima. Se a Meta pedir site ou CNPJ
   que não existem, parar e ir para o passo 2.
2. **Plano B, Evolution:** `extras/evolution/docker-compose.yml`, parear por QR com um **chip
   secundário** (risco de bloqueio, ver "Qual API usar"). Não precisa de perfil Business nem de Funnel.
3. **Em qualquer caminho:** gravar um GIF de uns 15 s (nota no celular → `anotado ✓` → card no
   dumpbox) e pôr no README, trocando "testado só com mock" pelo caminho que funcionou.

Fora deste plano: template para lembrete fora da janela de 24 h e verificação da empresa (`141010`).

## Objetivo
As mesmas quatro funções do bot do Telegram (nota, lembrete, `?` para a IA e
comandos), só que no WhatsApp. **Zero lógica nova**: o canal chama `canais/base.tratar`
e o `lembretes.py` passa a ter dois destinos.

Bônus que já existe: o classificador entende o formato de cópia do WhatsApp
(`classifier.blocos_zap`, datas relativas à hora da mensagem). Encaminhar uma conversa
para o próprio bot já funciona bem.

## Qual API usar

| Opção | Como conecta | Prós | Contras |
|-------|--------------|------|---------|
| **Evolution API** (recomendada para uso pessoal) | Container Docker local, pareia por QR como o WhatsApp Web, avisa o dumpbox por webhook **em localhost** | Não expõe o PC, sem custo, sem aprovação da Meta. Ainda treina Docker (item 4 da lista de estudo) | Não oficial: viola os termos do WhatsApp e há risco de bloqueio do número. **Usar um número separado, nunca o principal** |
| **WhatsApp Cloud API** (oficial, Meta) | Webhook público HTTPS (precisa de Tailscale Funnel ou VPS) + token de app da Meta | Oficial, é o que cliente de freelance pede | Conta Meta Business, número verificado, janela de 24 h, templates aprovados para mensagem iniciada pelo bot (o lembrete precisa de template) |

Decisão: **implementar a interface pela Evolution primeiro** (mais rápido de provar) e
deixar `canais/whatsapp.py` com duas classes pequenas e o mesmo contrato:
`receber(payload) -> (remetente, msg_id, texto)` e `enviar(numero, texto)`. Trocar para
a Cloud API depois é trocar a classe e a configuração, não o resto.

## Arquivos

| Arquivo | O que faz |
|---------|-----------|
| `backend/dumpbox/canais/whatsapp.py` | `Evolution` e `CloudAPI`, ~60 linhas cada. |
| `api.py` | `POST /api/canais/whatsapp` (webhook). Autenticação por segredo compartilhado no header (`DUMPBOX_ZAP_SEGREDO`), não pelo login da tela. Na Cloud API: `GET` de verificação (`hub.challenge`) + checagem da assinatura `X-Hub-Signature-256` (HMAC do corpo com o app secret). |
| `extras/evolution/docker-compose.yml` | Sobe a Evolution API com volume em `D:\`, nunca em `C:\`. |
| `lembretes.py` | `DUMPBOX_AVISOS=telegram,whatsapp` escolhe os destinos. |

## Fluxo

```
WhatsApp ─► Evolution (Docker) ─► POST localhost:8000/api/canais/whatsapp
              header segredo ok?  não → 401
              evento ≠ mensagem recebida, ou mensagem enviada por mim → 200 e ignora
              remetente ∉ DUMPBOX_ZAP_PERMITIDOS → 200 e ignora
              base.tratar(c, "whatsapp", numero, msg_id, texto) → resposta
              Evolution.enviar(numero, resposta)
```
Webhook responde 200 rápido. A resposta vai por chamada separada (a Meta reenvia se
demorar mais de ~10 s).

## Cuidados específicos
- **Loop**: o webhook também recebe as mensagens que o bot envia (`fromMe`). Ignorar
  sempre, senão o bot responde a si mesmo.
- **Cloud API, janela de 24 h**: fora dela só vai template aprovado. O lembrete precisa
  de um template "lembrete_tarefa" com variável `{{1}}`. Documentar isso no README.
- **Áudio e foto**: fora de escopo. Responder "só texto por enquanto".
- **Número no log**: guardar só os 4 últimos dígitos (LGPD).

## Testes
- Payloads de exemplo da Evolution e da Cloud API **inventados**, dentro de `tests/test_canais.py`.
- Segredo errado dá 401, `fromMe` é ignorado, mensagem duplicada (mesmo `msg_id`) não
  duplica, e com a Cloud API a assinatura inválida dá 401.
- Mesma bateria de `base.tratar` do Telegram (já coberta).

## Pronto quando
- [x] Nota pelo WhatsApp vira item (Cloud API, número de teste real)
- [ ] Resposta chega no celular (falta perfil da empresa na Meta)
- [ ] Lembrete chega pelo WhatsApp (Evolution)
- [x] Classe `CloudAPI` com teste de assinatura, mesmo sem conta Meta ativa
- [ ] README: aviso do risco da Evolution + passo a passo do Docker

## Fora de escopo
Grupos, mídia, múltiplos usuários, envio em massa, template de marketing.
