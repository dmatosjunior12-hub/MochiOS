# ABI experimental RV32 / QEMU

Chamadas de U-mode usam `ecall`, operação em `a0`, argumentos em `a1`/`a2`, resultados nos mesmos registradores. Não é ABI Linux, nem interface estabilizada. Registradores sem atualização declarada permanecem do contexto salvo; a demo verifica apenas o subconjunto que utiliza. Valores são palavras de 32 bits. Chamadas desconhecidas retornam BAD. `ecall` avança o PC em 4; faltas encerram a tarefa e não reiniciam a instrução.

| a0 | Operação | Argumentos | Comportamento |
|---:|---|---|---|
| 1 | receive | nenhum | Bloqueia até receber uma chamada ou, para supervisor 0, evento terminal. IPC: a0=OK, a1=origem, a2=dado. Evento: a0=0x100, a1=tarefa, a2=1 (falha) ou 2 (saída), a3=código de saída ou, em falha, a causa (mcause); a4=endereço (mtval) em falha e zero em saída. |
| 2 | call | a1=destino, a2=dado | Verifica ACL e estado; se estiver recebendo, entrega, bloqueia em Reply_Wait até resposta ou morte do destino. Caso contrário retorna erro imediatamente. Sem fila de remetentes. |
| 3 | reply | a1=cliente, a2=dado | Exige cliente em Reply_Wait com vínculo ao chamador. Acorda cliente com a0=OK, a1=dado; responde OK ao servidor. |
| 4 | exit | a1=código | Encerra tarefa sem retorno; a saída do supervisor é falha do sistema. |
| 5 | sleep | a1=1..10.000.000 ticks | Um único timer global; retorna OK ao acordar, BUSY se ocupado, BAD fora dos limites. Timer usa mtime/mtimecmp hart 0 do QEMU. |
| 6 | yield | nenhum | Retorna OK e reavalia prioridades estritas; **não garante** que outra tarefa executará. |
| 7 | fim de demo | a1=0 sucesso; outro=falha | Reservado ao supervisor 0, encerra QEMU; não é syscall portável. Outros recebem DENIED. |

Códigos: OK=0, BUSY=1, BAD=2, DENIED=3, DEAD=4, EVENT=0x100. Política compilada: tarefa 1 e tarefa 2 podem iniciar chamadas apenas à tarefa 0; tarefa 0 não tem permissão de iniciar chamadas. Reply só é possível pelo vínculo salvo; isso é uma ACL fixa, **não um sistema geral de capabilities delegáveis**.

O supervisor pode receber eventos pendentes de tarefas já mortas. Para cada tarefa há bits separados de falha e saída; na configuração suportada uma tarefa morre uma única vez. Seleção por menor ID, falha antes de saída para o mesmo ID. Não há reinício ou fila arbitrária. O evento de falha inclui a causa (`mcause`) em `a3` e o endereço (`mtval`) em `a4`, capturados no instante da falha mesmo que a entrega ao supervisor fique pendente. Se todos bloquearem e não houver timer, o protótipo finaliza com falha; não há detecção geral de deadlock.
