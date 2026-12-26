# Fatia 2 — especificação dos testes de transição e invariantes

Complementa `docs/ESTADOS.md`. Aqui ficam os casos de teste que devem ser implementados em `tests/` (host, contra `Mochi_Core`) e os casos de mutação dos invariantes.

**Status: especificação, não executada.** Os resultados esperados foram derivados por leitura de `kernel/mochi_core.adb` (função `Step`, `Kill`, `Deliver_Event`). Eles devem ser confirmados ao rodar o teste. Qualquer divergência é um achado: ou o código ou o documento estão errados.

Convenções: `T0`, `T1`, `T2` são as tarefas (ID 0, 1, 2). "Estado inicial" descreve apenas o que difere de `Reset`. Em `Reset`, todas as tarefas estão `Ready`, `Current = 0`, sem timer e sem pendências.

---

## A. Transições permitidas (devem produzir o resultado indicado)

| # | Estado inicial | Entrada | Resultado esperado |
|---|---|---|---|
| A1 | `Reset` (`Current = 0`, `T0 Ready`) | `System_Call` op 1 em T0 | `T0 = Receiving`; nenhuma tarefa `Ready`; sem timer → `Stop_Failure` |
| A2 | `Current = 1` | op 1 em T1 | `T1 = Receiving`; `Resume`, `Next = 0` (T0 é a menor `Ready`) |
| A3 | `T0 = Receiving`, `Current = 1` | op 2, a1 = 0, a2 = `0x42` (T1 chama T0) | `T1 = Reply_Wait`, `Peer = 0`; `T0 = Ready`; `T0.a0 = Ok`, `T0.a1 = 1`, `T0.a2 = 0x42`; `Resume`, `Next = 0` |
| A4 | `Current = 1`, `T1 Reply_Wait` com `Peer = 0`, `T0 Ready` | op 3, a1 = 1, a2 = `0x99` (T0 responde a T1) | `T1 = Ready`; `T1.a0 = Ok`, `T1.a1 = 0x99`; `T0.a0 = Ok`; `Resume`, `Next = 0` |
| A5 | `Current = 1` | op 5, a1 = 10 (T1 dorme) | `T1 = Sleeping`, `Timer_Armed`, `Timer_Owner = 1`; `D.Timer = Arm_Timer`, `Timer_Delta = 10`; `Resume`, `Next = 0` |
| A6 | `T0 Ready`, `T1 Sleeping`, timer armado, dono T1 | `Timer_Interrupt` | `T1 = Ready`, `T1.a0 = Ok`, timer desarmado; `Resume`, `Next = 0` (T0 é a menor `Ready`) |
| A7 | `T0 = Receiving`, `Current = 1`, op 4 a1 = 5 (T1 sai) | — | `T1 = Dead`, `Exit_Code = 5`, bit de `Pending_Exit` de T1; entrega: `T0.a0 = 0x100`, `T0.a1 = 1`, `T0.a2 = 2`, `T0.a3 = 5`, `T0.a4 = 0`; `Resume`, `Next = 0` |
| A8 | `T0 = Receiving`, `Current = 1` | `User_Fault`, a1 = 5 (mcause), a2 = `0x80014000` (mtval) | `T1 = Dead`; `Fault_Cause = 5`, `Fault_Tval = 0x80014000`; entrega: `T0.a2 = 1`, `T0.a3 = 5`, `T0.a4 = 0x80014000`; `Resume`, `Next = 0` |
| A9 | `Current = 1`, `T0 Receiving`, `T2 Receiving` | op 5, a1 = 10 (T1 dorme) | `T1 = Sleeping`, timer armado (dono T1); nenhuma tarefa `Ready`, timer armado → `Idle`; `Current` permanece 1 e aponta para tarefa `Sleeping` (ver I6) |
| A10 | `Current = 0` | op 7, a1 = 0 | `Stop_Success` |
| A11 | `Current = 0` | op 7, a1 = 1 | `Stop_Failure` |
| A12 | `Current = 1` | op 7, a1 = 0 | `T1.a0 = Denied`; `Resume`, `Next = 0` |
| A13 | Qualquer | `Unexpected_Interrupt` | `Stop_Failure` |

---

## B. Transições inválidas (devem retornar erro, sem mudar o estado da tarefa)

| # | Estado inicial | Entrada | Resultado esperado |
|---|---|---|---|
| B1 | `Current = 1`, `T0 Ready` | op 2, a1 = 0 (T0 não está `Receiving`) | `T1.a0 = Busy`; T1 continua `Ready` |
| B2 | `Current = 1` | op 2, a1 = 2 (T2 não é `Receiving`, mas ACL nega primeiro) | `T1.a0 = Denied` (ACL verificada antes do estado) |
| B3 | `Current = 2`, `T0 Receiving` | op 2, a1 = 1 | `T2.a0 = Denied` (`Allowed_Send(2)` não tem bit de T1) |
| B4 | `Current = 1` | op 2, a1 = 3 | `T1.a0 = Bad` |
| B5 | `Current = 0`, `T1 Reply_Wait` com `Peer = 0` | op 3, a1 = 3 | `T0.a0 = Bad` |
| B6 | `Current = 0`, `T1 Ready` | op 3, a1 = 1 | `T0.a0 = Bad` (cliente não está `Reply_Wait`) |
| B7 | `Current = 0`, `T1 Reply_Wait` com `Peer = 2` | op 3, a1 = 1 | `T0.a0 = Bad` (vínculo com outro servidor) |
| B8 | `Current = 1` | op 5, a1 = 0 | `T1.a0 = Bad`; T1 continua `Ready` |
| B9 | `Current = 1` | op 5, a1 = 10 000 001 (> `Max_Delay`) | `T1.a0 = Bad` |
| B10 | `Timer_Armed` com dono T1 | op 5, a1 = 10 em T2 | `T2.a0 = Busy`; timer não muda |
| B11 | `Current = 1` | op 99 (desconhecida) | `T1.a0 = Bad` |
| B12 | `Current = 1` | op 7, a1 = 0 | `T1.a0 = Denied` (repetição de B-A12, para cobrir a ramificação) |
| B13 | Sem timer armado, nenhuma `Ready` | `Timer_Interrupt` | `Stop_Failure` |
| B14 | `T1 Sleeping` mas `Timer_Armed = False` (estado inválido, forçado por teste) | `Timer_Interrupt` | `Stop_Failure` (nenhum dono válido) |
| B15 | `Current = 0` | `User_Fault` | `Stop_Failure` (falha da tarefa 0) |

---

## C. Morte e limpeza

| # | Estado inicial | Entrada | Resultado esperado |
|---|---|---|---|
| C1 | `T1 Sleeping` (dono do timer), `Current = 1` | `User_Fault` em T1 | `T1 = Dead`; `D.Timer = Cancel_Timer`; `Timer_Armed = False` |
| C2 | `T1 Reply_Wait` com `Peer = 0`, `Current = 0` | `User_Fault` em T0 | `Stop_Failure` (ver B15); `T1` vai a `Ready` com `a0 = Dead` |
| C3 | `T1 Reply_Wait` com `Peer = 2`, `Current = 2` | `User_Fault` em T2 | `T1 = Ready`, `T1.a0 = Dead`; `T2 = Dead` |
| C4 | `T2 Reply_Wait` com `Peer = 0`, `Current = 0` | op 4 em T0 (`exit`) | `Stop_Failure` (saída da tarefa 0); `T2` vai a `Ready` com `a0 = Dead` |
| C5 | Evento pendente para T1 e T0 `Ready` (não `Receiving`) | op 1 em T0 | `Deliver_Event` entrega o evento na chamada seguinte de `receive`; `Pending_Fault` limpo ao entregar |
| C6 | `Pending_Fault` com bit de T1, T0 `Ready` e sem chamar `receive` | nenhuma chamada de T0 | evento permanece pendente, sem perda (I8) |

---

## D. Mutações de invariantes (o teste deve falhar)

Cada mutação altera o estado diretamente antes de chamar `Step`. O teste precisa **detectar** o estado inválido (via função de verificação de invariante, quando existir) ou mostrar comportamento incorreto.

| # | Mutação | Invariante violado | Detecção esperada |
|---|---|---|---|
| D1 | `T1.Status := Dead`, depois op 5 em T1 | I1 | `Step` não deve transformar T1 em `Sleeping` |
| D2 | `T1.Status := Dead`, depois `Timer_Interrupt` com `Timer_Owner = 1` | I1 | não deve ressuscitar T1 |
| D3 | `T1 Reply_Wait` com `Peer = 2`, `T2 Dead` | I3 | `reply` de T2 deve retornar `Bad` (não pode haver resposta a morto) |
| D4 | `T1 Sleeping` sem `Timer_Armed` | I4 | `Timer_Interrupt` → `Stop_Failure` (B14) |
| D5 | `Timer_Armed = True` sem tarefa `Sleeping` | I4 | detectar no verificador |
| D6 | `Pending_Fault` com bit de T0 (tarefa viva) | I5 | detectar no verificador |
| D7 | `Current` apontando para `Dead` em `Resume` | I2/I6 | `Post` de `Step` deve falhar (já expresso) |

---

## E. Achados desta especificação (confirmar no teste)

1. **Ramo `Status_Dead` da chamada é inalcançável pela política atual.** `Allowed_Send` só permite destino 0. Se T0 estiver `Dead`, o sistema já parou. O ramo existe, mas não tem caminho de teste válido sob a ACL fixa. Precisa de teste com ACL alterada (quando a Fatia 11 existir) ou de remoção.
2. **A chamada pode ser negada antes de verificar estado (B2, B3).** A ordem é ACL → morto → ocupado. Isso precisa estar documentado na ABI.
3. **`yield` não altera escalonamento (A9).** Confirmação do achado 1 de `ESTADOS.md`.
4. **D7 depende de contrato que já existe, mas só o `Post` cobre `Resume`.** Estados em `Idle` não têm contrato (I6).

---

## F. Ordem de implementação

1. Testes A1–A13 e B1–B15 em `tests/core_transitions_host.adb`, com a mesma estrutura de `tests/core_host.adb`.
2. Funções de verificação de invariante (`Invariant_Ok (S : State) return Boolean`) em `kernel/`, usadas pelos testes C e D.
3. Contratos (`Pre`/`Post`/`Type_Invariant`) para I1, I3, I4, I5, I6 e rodar GNATprove.
4. Registrar no `docs/RELEASE.md` o resultado real de cada teste.
