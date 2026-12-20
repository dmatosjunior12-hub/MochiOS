# Stub para __gnat_last_chance_handler, necessário pelo runtime GNAT light
# quando exceções não são tratadas. Entra em loop infinito aguardando interrupção.
.section .text
.globl __gnat_last_chance_handler
__gnat_last_chance_handler:
1:	wfi
	j	1b
