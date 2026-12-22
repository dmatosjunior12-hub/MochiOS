# MochiOS v0.4-alpha — protótipo experimental

**Esta versão não é um sistema operacional completo nem está pronta para produção.** É um incremento auditável para **QEMU `virt` RV32**, em um único hart. A licença do projeto é MIT; o aviso genérico de titularidade é provisório e deve ser confirmado pelo titular. Não é uma porta para ESP32 e não há compatibilidade Linux, FreeRTOS ou ESP-IDF.

## O que funciona neste perfil

- Núcleo Ada compartilhado entre firmware e teste host, com estados explícitos, `SPARK_Mode`, checagens e contratos. `make prove` executa GNATprove 16.2.0 sobre o núcleo `mochi_core`: análise de fluxo e prova nível 2 concluem **todas as verificações provadas** (16 no total, sem `pragma Assume`). O escopo é o núcleo; o adaptador `mochi.adb`, o assembly e as invariantes de concorrência não estão provados.
- Três tarefas U-mode estáticas: supervisor, cliente e worker; memória configurada por tarefa com PMP no QEMU.
- IPC síncrono de uma palavra: `receive`, `call`, `reply`; ACL fixa por tarefa, checagem de destinatário, vínculo da resposta e retorno `BUSY`, `BAD`, `DENIED` ou `DEAD`.
- Morte/falha de tarefa encerra permanentemente o domínio, acorda clientes aguardando sua resposta e registra evento para o supervisor; eventos por tarefa podem ficar pendentes.
- Um timer físico one-shot compartilhado permite `sleep` e acorda a tarefa, inclusive preemptando outra que esteja em U-mode. Se não houver tarefa pronta, há um caminho de espera em M-mode. **Não é escalonamento por quantum nem timer de uso geral.**
- Um cenário QEMU demonstra IPC, falta de memória, notificação, preempção real no loop do worker, preservação dos registradores exercitados e término. Outros cenários testam espera, chamadas rejeitadas e duas leituras negadas por PMP.

A saída serial é **instrumentação da demo**. Não é um subsistema de logs do kernel genérico. As mensagens relacionadas a IPC/tarefas usam IDs e operações do exemplo; outras aplicações não devem interpretar esses textos como uma interface estável.

## Estrutura

`kernel/` contém máquina de estados e adaptador; `arch/riscv32/` contém boot, traps, PMP, linker e MMIO específicos do QEMU; `user/` é a demo; `tests/` e `scripts/` contêm regressões; `proof/` é o projeto de prova executado com GNATprove (escopo: `mochi_core`); `artifacts/` registra evidências da execução desta entrega. Leia `docs/VISAO.md`, `docs/ARQUITETURA.md`, `docs/ABI.md` e **`docs/AUDITORIA.md`** antes de usar ou revisar.

## Construir e executar

Requisitos: GNU make, shell POSIX, Python 3, `timeout`, binutils para RISC-V, GCC com frontend Ada para RV32 e QEMU com `qemu-system-riscv32`. Host tests exigem `gnatmake` e runtime de desenvolvimento Ada do host. O Makefile assume o prefixo `riscv64-elf-` no `PATH`; `CROSS`/`CC`/`ADA_CC` são sobrescrevíveis e `ADA_RUNTIME` só é preciso quando as unidades `.ali` do runtime ficam fora dos caminhos padrão do compilador (ex.: `make ADA_RUNTIME=/caminho/para/lib/gnat/light-rv32imac/gnat all`). Foram usados GCC/GNAT cross **14.2.0**, GNAT host **14.2.0**, binutils **2.44** e QEMU **10.0.13**. Outro toolchain pode gerar símbolos Ada adicionais, que devem falhar no link e ser analisados; ter o prefixo no `PATH` não significa que foi testado.

```sh
make clean all verify-elf test mutations audit
make host-test host-mutations
# Opcional: apenas se GNATprove estiver instalado e o projeto for adequado à versão:
make prove
```

`test` inclui duas execuções da demo, caminho idle, testes negativos de syscall e testes de isolamento. `mutations` e `audit` fazem builds temporários para injetar falhas; a mutação do timer espera timeout. `audit` **não substitui auditoria humana**. `trace` imprime a primeira das duas traces; o EPC do timer pode variar dentro do loop do worker. Exemplos de seleção explícita: `make CC=riscv64-linux-gnu-gcc-14 CROSS=riscv64-linux-gnu- audit`; `QEMU=/caminho/qemu-system-riscv32 make test`. O código compila com verificações, sem `-gnatp`; nenhum runtime Ada completo é ligado.

Para executar manualmente:

```sh
qemu-system-riscv32 -machine virt -m 16M -smp 1 -nographic \
  -bios none -kernel build/mochi.elf
```

O finisher do QEMU usa retorno 0 para sucesso e 1 para falha. Os testes requerem esse comportamento do modelo `virt`. A imagem `artifacts/mochi.elf` é fornecida para inspeção; reconstrua a partir do código antes de confiar em um resultado.

## Limites essenciais

Prioridades fixas (0 mais alta): não há justiça nem quantum, e uma tarefa pronta de prioridade alta pode impedir o progresso de outras. Existe apenas um timer pendente, sem fila de timers; apenas três tarefas e uma política fixa de envio. A demo usa assembly e um ABI experimental de registradores, não APIs Ada/C para aplicativos. Não há drivers genéricos, armazenamento, rede, processo dinâmico, multiprocessamento, watchdog, reinício de tarefas, gestão geral de memória, sistema de arquivos nem infraestrutura de produto. PMP e CLINT foram exercitados somente no QEMU, com riscos descritos no relatório; não se deve inferir isolamento, robustez ou segurança em hardware real. Esta entrega não completa todas as fatias do roteiro de portabilidade.
