/* smmcall: issue one Dell i8k SMM command (same mechanism as the kernel's dell-smm-hwmon) and print the result.
   Usage: taskset -c 0 smmcall <cmd hex> [ebx hex].  Exit 0 if the BIOS accepted it. No flash access. */
#include <stdio.h>
#include <stdlib.h>
#include <sys/io.h>
int main(int c, char **v) {
  if (c < 2) return 2;
  unsigned cmd = strtoul(v[1], 0, 16), ebx = c > 2 ? strtoul(v[2], 0, 16) : 0, eax = cmd, ecx = 0, edx = 0, esi = 0, edi = 0;
  if (ioperm(0xb2, 1, 1) || ioperm(0x84, 1, 1)) { perror("ioperm"); return 3; }
  asm volatile("outb %%al,$0xb2\n\toutb %%al,$0x84"
               : "+a"(eax), "+b"(ebx), "+c"(ecx), "+d"(edx), "+S"(esi), "+D"(edi) : : "memory");
  int ok = !((eax & 0xffff) == 0xffff || eax == cmd);
  printf("cmd=0x%04x -> eax=0x%08x ebx=0x%08x %s\n", cmd, eax, ebx, ok ? "OK" : "REJECTED");
  return ok ? 0 : 1;
}
