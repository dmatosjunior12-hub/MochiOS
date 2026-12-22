# Auditoria e próximos passos

## Evidências

`artifacts/` contém ELF/mapa da compilação da entrega, logs dos comandos, headers ELF, saída serial, trace e hashes. Eles são evidências reproduzíveis, não certificação. O teste host percorre 12.000 combinações **tipadas sintéticas**, incluindo estados não necessariamente alcançáveis; isso não cobre todas as entradas, nem prova invariantes ou ausência de falhas. A execução real valida a demo e casos descritos nos scripts. Mutações têm escopo limitado; a não detecção de outros defeitos continua possível.

GNATprove 16.2.0 (FSF) foi executado sobre `mochi_core` via `make prove`: análise de fluxo (6 verificações) e prova nível 2 (10 verificações) concluem com todas as verificações provadas, sem `pragma Assume`. Evidência em `artifacts/gnatprove-status.txt` e `artifacts/gnatprove-run.txt`. O escopo cobre apenas o núcleo `mochi_core`; o adaptador `mochi.adb`, o assembly e as invariantes de concorrência não estão provados, e provas não substituem revisão humana. Com `-gnata`, uma pós-condição adulterada foi detectada e o hook de falha foi exercitado em QEMU. Hooks GNAT 14 são fail-stop, não fornecem exceções Ada. O `memset` bare-metal foi incluído porque o compilador o gerou; outros símbolos não resolvidos falham no link. Compatibilidade/ABI devem ser revistas para outros compiladores.

## Pontos críticos para revisão independente

1. Trap antes de instalar `mtvec`, traps aninhadas, sequência `mscratch`/MPP e risco da escrita scratch antes de confirmar privilégio; tratamento de `mstatus`, habilitação MPIE, preservação completa de registradores e PC na interrupção. Os testes de injeção são exemplos, não cobertura exaustiva.
2. PMP limitado ao `virt` emulado, permissões/granularidade NAPOT, entradas bloqueadas/ausentes, readback, configuração de todas as entradas, sincronização `sfence.vma` definida pela BSP e coerência de memória. Não há proteção de M-mode, MMIO travado, DMA ou prova de W^X universal. Flags ELF não impõem permissões M-mode.
3. Timer CLINT/hart 0, rollover, acesso ordenado em RV32, possível atraso de propagação MTIP, janela entre polling e WFI, frequência/ticks, timer mascarado e comportamento de WFI/interrupts na implementação física. O teste não prova correção em todas as máquinas. O teste de timer mascarado depende de timeout externo; não existe watchdog interno.
4. A pilha kernel tem canário diagnóstico, não guarda de hardware. Não existe detecção completa de corrupção/overflow de pilha, exceção Ada recuperável ou medição de WCET/latência.
5. Verificar invariantes entre estados, autorização, entrega de eventos pendentes, bloqueio/desbloqueio, vulnerabilidades de starvation/deadlock e informação `mtval` descartada. A política estática não equivale a capabilities completas. Não há prova de ausência de perda de evento além das hipóteses do modelo sem reinício.
6. User sections e ABI são específicos da demo. Auditabilidade da origem e binário por hashes não garante segurança, implementação completa ou adequação para produção.

## Fatias restantes (não implementadas)

- Configuração declarativa de tarefas, prioridades e ACL; múltiplos emissores, filas/limites, suspensão/cancelamento, capabilities conforme modelo de segurança; timers por tarefa e política temporal clara, quantums se necessários.
- Runtime e API de aplicações documentada, carregamento, configuração de memória, drivers, watchdog e tratamento de falhas para cada plataforma.
- BSP física com placa ESP32 explicitamente escolhida (ex.: C3 ou C6), toolchain, linker, timer/IRQ/PMP próprios e testes em hardware; não supor que CLINT ou `sfence.vma` do QEMU existam ali.
- Segunda família real de arquitetura, separação dos contratos de contexto/timer/isolamento, execução e regressões nessa família. Sem isso, portabilidade continua intenção arquitetural, não suporte demonstrado.
- Provas GNATprove estendidas além do núcleo `mochi_core` (adaptador, invariantes mais fortes como ausência de perda de evento) e testes independentes de concorrência/segurança. Compatibilidade FreeRTOS/ESP-IDF é trabalho futuro opcional, não existente.
