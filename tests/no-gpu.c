// SPDX-License-Identifier: GPL-2.0-or-later
// Lets KWin draw with the processor on machines without a graphics card, such as build servers.
// It pretends that /dev/udmabuf exists and hands KWin plain memory in its place. Load it with LD_PRELOAD.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <fcntl.h>
#include <stdarg.h>
#include <string.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <linux/udmabuf.h>
#include <linux/dma-buf.h>
static int is(const char*p){return p&&!strcmp(p,"/dev/udmabuf");}
#define OP(n) int n(const char*p,int f,...){va_list a;va_start(a,f);int m=(f&(O_CREAT|O_TMPFILE))?va_arg(a,int):0;va_end(a);int(*r)(const char*,int,...)=dlsym(RTLD_NEXT,#n);return is(p)?r("/dev/null",O_RDWR|O_CLOEXEC):r(p,f,m);}
OP(open) OP(open64)
int ioctl(int fd,unsigned long q,...){va_list a;va_start(a,q);void*p=va_arg(a,void*);va_end(a);
 if(q==UDMABUF_CREATE){struct udmabuf_create*c=p;return fcntl(c->memfd,F_DUPFD_CLOEXEC,3);}
 if(q==DMA_BUF_IOCTL_SYNC)return 0;
 int(*r)(int,unsigned long,...)=dlsym(RTLD_NEXT,"ioctl");return r(fd,q,p);}
