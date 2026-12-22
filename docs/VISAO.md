# Visão do MochiOS

> Registro acordado em 2026-12-22. Define a direção de arquitetura, linguagens
> e módulos externos do projeto; serve de base para o contrato de arquitetura.

## 1. Núcleo: âncora em Ada/SPARK

- O microkernel (`kernel/`: máquina de estados, adaptador e IPC) é escrito em
  **Ada com SPARK**.
- É a parte **confiável e auditável** do sistema: provado com GNATprove
  (escopo e evidências em `docs/AUDITORIA.md`), com contratos, testes host e
  cenários QEMU.
- O núcleo não se abre para acomodar drivers ou protocolos novos: ele é a
  **âncora**. O que se busca não é código congelado, e sim a **segurança e a
  resiliência que o microkernel em Ada proporciona**.

## 2. Resiliência: falha não derruba o sistema

- Cada tarefa roda como **domínio**, com memória isolada por PMP.
- Se um domínio falhar (fault, exceção, exit), o kernel **mata apenas aquele
  domínio**, acorda quem esperava por ele e registra evento para o
  supervisor — **o sistema continua rodando, sem reiniciar** (cenários
  `fault`, `isolation` e `failstop` em `tests/`).
- Um componente quebrado nunca é motivo para reiniciar o microkernel.

## 3. Módulos externos: "Frankenstein" — só o que for bom

- O restante do sistema é **montado de fora**: componentes de outros projetos
  (ex.: módulos do FreeRTOS como WiFi e Bluetooth) ficam no repositório para
  que, ao rodar em uma placa real, o suporte já esteja presente.
- Cada componente externo entra em **duas camadas**:
  - **como módulo** — código de terceiros versionado, atualizável do upstream
    sem que o MochiOS precise mantê-lo;
  - **como domínio** — execução como tarefa em U-mode com espaço próprio,
    isolada do núcleo pela PMP.
- Critério de seleção: **só o que for bom** — qualidade acima de lealdade a
  um projeto.
- Licenças compatíveis com a MIT do projeto (MIT, Apache-2.0); GPL não é
  misturado sem decisão explícita do mantenedor.

## 4. Linguagens

- **Código do projeto: Ada.** Se algum dia outra linguagem for necessária,
  que seja **Rust** — implementado com muito cuidado e testado antes de ser
  aceito (o mantenedor testa depois).
- **Módulos de terceiros**: vêm na linguagem deles (C, no caso do FreeRTOS) —
  aceita por serem externos e substituíveis; a regra acima vale para o código
  que escrevemos.
- **Assembly**: restrito ao arranque e ao trap entry — limitação do hardware,
  presente em qualquer linguagem (em Rust seria `core::arch::asm!`). Trechos
  conversíveis para Ada (drivers MMIO com `Volatile`, programas de usuário)
  são bem-vindos e reduzem a camada de montagem.

## 5. Honestidade de status

- Softwares para hardware real (WiFi, Bluetooth, rádio) ficam no repositório
  como suporte futuro, **marcados como não testados em hardware** até a fatia
  de segunda plataforma (o alvo atual é o QEMU `virt`, que não tem rádio).
- Nada é declarado como testado, provado ou suportado sem evidência
  (critério do `docs/PROMPT.md`).
