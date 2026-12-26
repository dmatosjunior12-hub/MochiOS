# Estados, eventos e invariantes do núcleo (Fatia 2)

Documento descritivo do `Mochi_Core` como está no código da v0.4-alpha (`kernel/mochi_core.ads`, `kernel/mochi_core.adb`). Ele registra o comportamento observado na leitura do código. **Não é uma prova** e não substitui os testes nem o GNATprove.

Status desta versão do documento: **descrição e invariantes identificados; invariantes ainda não codificados como contratos Ada**, exceto os já expressos (`Post` de `Step`, `Depends`).

---

## 1. Estados das tarefas

O código tem cinco valores em `Task_Status`. O roteiro fala em seis estados; o sexto, "executando", não é um valor separado no código.

| Estado (código) | Equivale ao roteiro | Significado |
|---|---|---|
| `Ready` | pronta | Pode ser escolhida pelo escalonador. A tarefa em execução também é `Ready`, identificada por `S.Current`. |
| `Receiving` | aguardando mensagem | Chamou `receive` (op 1) e espera chamada ou evento terminal. |
| `Reply_Wait` | aguardando resposta | Chamou `call` (op 2) e espera `reply` do destinatário (`Peer`). |
| `Sleeping` | dormindo | Chamou `sleep` (op 5); só sai por timer. |
| `Dead` | encerrada | Terminou por saída (op 4, op 7) ou falha. Estado absorvente. |

"Executando" = `Status = Ready` e índice igual a `S.Current`.

---

## 2. Eventos (entrada do `Step`)

`Step` recebe um `Trap_Kind` e, para chamadas de sistema, uma operação.

| Evento | Operação | Efeito principal |
|---|---|---|
| `System_Call` op 1 `receive` | — | Tarefa vai a `Receiving`. Se for a tarefa 0, entrega evento pendente, se houver. |
| `System_Call` op 2 `call` | a1 = destino, a2 = dado | Se destino recebe, entrega e bloqueia o chamador em `Reply_Wait`. Caso contrário retorna erro. |
| `System_Call` op 3 `reply` | a1 = cliente, a2 = dado | Exige cliente em `Reply_Wait` com `Peer` = chamador. Libera o cliente. |
| `System_Call` op 4 `exit` | a1 = código | Mata a tarefa como saída normal. |
| `System_Call` op 5 `sleep` | a1 = ticks (1 … `Max_Delay`) | Vai a `Sleeping` e arma o timer compartilhado. |
| `System_Call` op 6 `yield` | — | Retorna OK sem alterar estado. |
| `System_Call` op 7 controle da demo | a1 = 0 sucesso / ≠0 falha | Só tarefa 0. Encerra o sistema. |
| `System_Call` outra | — | Retorna `Status_Bad`. |
| `Timer_Interrupt` | — | Se há timer armado com dono `Sleeping`, acorda o dono. Senão, falha do sistema. |
| `User_Fault` | a1 = mcause, a2 = mtval | Grava causa e endereço na tarefa atual e a mata como falha. |
| `Unexpected_Interrupt` | — | Falha do sistema. |

---

## 3. Códigos de resposta

Entradas inválidas geram código de erro devolvido em `a0`. Erros internos ou condições fora da política geram **parada do sistema** (`Stop_Failure`). A diferença é:

- **Erro de entrada (devolvido ao chamador):** `Status_Bad` (2), `Status_Denied` (3), `Status_Busy` (1), `Status_Dead` (4).
- **Erro interno / parada:** `Stop_Failure` — falha de tarefa 0, interrupção inesperada, timer sem dono válido, ou ausência de tarefa pronta sem timer armado.

---

## 4. Transições permitidas

| De | Evento | Para | Condição |
|---|---|---|---|
| `Ready` | `receive` | `Receiving` | — |
| `Ready` | `call` OK | `Reply_Wait` (chamador); destino vai a `Ready` | destino `Receiving`, ACL permite |
| `Ready` | `sleep` OK | `Sleeping` | timer não armado, 1 ≤ ticks ≤ `Max_Delay` |
| `Ready` / qualquer | `exit` / falha | `Dead` | — |
| `Receiving` | evento entregue (tarefa 0) | `Ready` | evento pendente de tarefa dead |
| `Reply_Wait` | `reply` recebido | `Ready` | cliente com `Peer` = servidor |
| `Reply_Wait` | servidor morre | `Ready` (resposta `Status_Dead`) | — |
| `Sleeping` | timer vence | `Ready` | `Timer_Owner` = tarefa |
| `Sleeping` | dono morre | `Dead` (timer cancelado) | — |

Seleção: o `Step` escolhe a tarefa `Ready` de **menor ID** (tarefa 0 tem precedência). Se não houver nenhuma, retorna `Idle` se um timer estiver armado, senão `Stop_Failure`.

---

## 5. Tabela de eventos por estado

Linhas: estado da tarefa. Colunas: evento. "—" = evento não se aplica nesse estado (retorna erro ou não é possível).

| Estado | receive | call | reply | exit | sleep | yield | timer | fault |
|---|---|---|---|---|---|---|---|---|
| `Ready` (corrente) | → `Receiving` | ver §4 | erro se cliente não espera | → `Dead` | → `Sleeping` ou `Busy` | OK | — | → `Dead` |
| `Receiving` | — (não é corrente) | entrega | — | — | — | — | — | — |
| `Reply_Wait` | — | — | — | — | — | — | — | — |
| `Sleeping` | — | — | — | — | — | — | → `Ready` (se dono) | — |
| `Dead` | — | `Status_Dead` | erro | — | — | — | — | — |

Observação: o `Step` assume que só a tarefa corrente executa eventos de chamada. Tarefas `Receiving`, `Reply_Wait` e `Sleeping` **não** executam, por isso as colunas delas estão vazias.

---

## 6. Invariantes

Os invariantes abaixo foram identificados na leitura do código. Cada um indica se já está **expresso como contrato**, se está **apenas descrito** ou se é **violado ou ambíguo**.

| ID | Invariante | Situação |
|---|---|---|
| I1 | `Dead` é absorvente: nenhuma transição leva uma tarefa `Dead` a outro estado. | Descrito. Sem contrato. A leitura confirma: `call` checa `Dead`; `reply` exige `Reply_Wait`; timer exige `Sleeping`; `Deliver_Event` só age se tarefa 0 `Receiving`. |
| I2 | Quando `Resume`, a tarefa escolhida é `Ready` e é `S.Current`. | **Expresso** (`Post` de `Step`). |
| I3 | Uma tarefa em `Reply_Wait` tem `Peer` que não está `Dead`. | Descrito. Se o servidor morre, o cliente volta a `Ready` (§4). Sem contrato. |
| I4 | No máximo uma tarefa `Sleeping`; ela é o `Timer_Owner`; `Timer_Armed` ⇔ existe `Sleeping`. | Descrito. Sem contrato. Mantido por `sleep`, `Timer_Interrupt` e `Kill`. |
| I5 | Bits de `Pending_Fault` e `Pending_Exit` só são setados para tarefas `Dead`, e cada tarefa morre uma única vez. | Descrito. Sem contrato. Depende de `Kill` só ser chamado para `S.Current` com status `Ready`. |
| I6 | Em `Idle` ou `Stop_Failure`, `S.Current` pode apontar para tarefa que não está `Ready` (ex.: `Sleeping`, `Receiving` ou `Dead`). | **Ambíguo**: o invariante I6 não vale fora de `Resume`. Documentado aqui como exceção. |
| I8 | Eventos pendentes não são perdidos: cada morte gera no máximo um bit, que fica pendente até entrega. | Descrito. Limitação: se a tarefa 0 nunca recebe, eventos ficam pendentes sem fila. |
| I9 | Ausência de deadlock. | **Não garantido.** Se todas bloqueiam e não há timer, o sistema para com falha (`Stop_Failure`); isso é uma escolha, não uma prova. |

---

## 7. Achados da leitura (candidatos a correção ou teste)

Estes pontos foram encontrados durante a documentação. **Nenhum foi corrigido nesta fatia.** Cada um precisa de decisão ou de teste:

1. **`yield` (op 6) não altera escalonamento.** A seleção é sempre por menor ID, então "ceder" não tem efeito. O comentário do código diz "within strict fixed-priority policy". A fatia 7 precisa definir a semântica.
2. **Timer espúrio mata o sistema.** `Timer_Interrupt` sem dono `Sleeping` gera `Stop_Failure`. É uma política defensiva, mas precisa estar registrada como decisão.
3. **Tarefas 1 e 2 só podem chamar a tarefa 0.** A ACL está fixa no código (`Allowed_Send`). Isso já está documentado em `docs/ABI.md`.
4. **Falha da tarefa 0 encerra o sistema.** Coerente com o modelo atual (sem reinício), mas precisa ser explicitado como política.
5. **`Peer` de tarefa morta não é limpo.** Não causa erro, porque as checagens de status vêm antes, mas é um estado residual que deve ser testado.
6. **Teste de I1, I4 e I8 não existe como teste dedicado.** Hoje, esses invariantes são verificados apenas indiretamente pelos cenários do host e do QEMU.

---

## 8. Próximos passos desta fatia

- Transformar I1, I3, I4, I5, I6 em contratos (`Pre`/`Post`/`Type_Invariant` ou funções de verificação) e rodar GNATprove sobre `mochi_core`.
- Criar testes de transições inválidas, uma por linha da tabela §5 que retorna erro.
- Decidir os pontos da §7 (principalmente `yield` e timer espúrio), porque eles afetam a fatia 7.
