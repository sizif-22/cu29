// The real libinput and the real plugin, with a pretend finger. The fake device answers what the touchpad would.
#define _GNU_SOURCE
#include <libinput.h>
#include <linux/input.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <sys/syscall.h>
#include <sys/ioctl.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <poll.h>
#include <time.h>
#include <errno.h>
#include <math.h>
#define U 24
#define W (99*U)
#define H (66*U)
static int rd=-1, wr=-1;
static void bit(unsigned char*b,int n,int len){ if(n/8<len) b[n/8]|=1<<(n%8); }
int ioctl(int fd, unsigned long rq, ...){
  va_list ap; va_start(ap,rq); void*p=va_arg(ap,void*); va_end(ap);
  if(fd!=rd) return syscall(SYS_ioctl,fd,rq,p);
  int nr=_IOC_NR(rq), sz=_IOC_SIZE(rq); int last=nr==0x0a&&p?*(int*)p:0;
  if(_IOC_TYPE(rq)!='E'){ errno=ENOTTY; return -1; }
  if(rq==EVIOCSCLOCKID||rq==EVIOCGRAB) return 0;
  if(sz&&_IOC_DIR(rq)&_IOC_READ) memset(p,0,sz);
  if(rq==EVIOCGVERSION){*(int*)p=0x10001;return 0;}
  if(rq==EVIOCGID){struct input_id*i=p;i->bustype=0x18;i->vendor=0x2808;i->product=0x0101;i->version=0x100;return 0;}
  if(nr==0x06){strncpy(p,"FTCS0038:00 2808:0101 Touchpad",sz);return 31;}
  if(nr==0x07||nr==0x08){errno=ENOENT;return -1;}
  if(nr==0x09){((unsigned char*)p)[0]=5;return sz<4?sz:4;}
  if(nr==0x0a){int*c=p; if(sz>=4&&last==ABS_MT_TRACKING_ID)for(int i=1;i<sz/4;i++)c[i]=-1; return 0;}
  if(nr>=0x20&&nr<0x40){unsigned char*b=p; switch(nr-0x20){
    case 0: bit(b,EV_KEY,sz);bit(b,EV_ABS,sz);bit(b,EV_MSC,sz);bit(b,0,sz);break;
    case EV_KEY: bit(b,BTN_LEFT,sz);bit(b,BTN_TOOL_FINGER,sz);bit(b,BTN_TOUCH,sz);bit(b,BTN_TOOL_DOUBLETAP,sz);bit(b,BTN_TOOL_TRIPLETAP,sz);bit(b,BTN_TOOL_QUADTAP,sz);bit(b,BTN_TOOL_QUINTTAP,sz);break;
    case EV_ABS: bit(b,ABS_X,sz);bit(b,ABS_Y,sz);bit(b,ABS_MT_SLOT,sz);bit(b,ABS_MT_POSITION_X,sz);bit(b,ABS_MT_POSITION_Y,sz);bit(b,ABS_MT_TOOL_TYPE,sz);bit(b,ABS_MT_TRACKING_ID,sz);break;
    case EV_MSC: bit(b,MSC_TIMESTAMP,sz);break;} return sz;}
  if(nr>=0x40&&nr<0x80&&(_IOC_DIR(rq)&_IOC_READ)){struct input_absinfo*a=p;int c=nr-0x40;
    if(c==ABS_X||c==ABS_MT_POSITION_X){a->maximum=W;a->resolution=U;} if(c==ABS_Y||c==ABS_MT_POSITION_Y){a->maximum=H;a->resolution=U;}
    if(c==ABS_MT_SLOT)a->maximum=4; if(c==ABS_MT_TRACKING_ID)a->maximum=65535; if(c==ABS_MT_TOOL_TYPE)a->maximum=2; return 0;}
  return 0; }
int fstat(int fd, struct stat*st){ int r=syscall(SYS_newfstatat,fd,"",st,0x1000); if(fd==rd){st->st_rdev=makedev(13,68);st->st_mode=S_IFCHR|0660;} return r; }
int fstat64(int fd, struct stat64*st){ return fstat(fd,(struct stat*)st); }
static int op(const char*p,int f,void*d){return rd;} static void cl(int fd,void*d){}
static const struct libinput_interface I={op,cl};
static void lg(struct libinput*l,enum libinput_log_priority p,const char*f,va_list a){ if(p>=LIBINPUT_LOG_PRIORITY_INFO){printf("   log: ");vprintf(f,a);} }
static long now(){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec*1000000L+t.tv_nsec/1000;}
static struct input_event q[64]; static int n; static struct libinput*li; static double px,py; static int btn,scr; static double sc;
static void e(int t,int c,int v){long u=now();q[n].time.tv_sec=u/1000000;q[n].time.tv_usec=u%1000000;q[n].type=t;q[n].code=c;q[n++].value=v;}
static void syn(){e(EV_SYN,0,0);if(write(wr,q,n*sizeof*q)<0)perror("w");n=0;}
static void pump(int ms){ long end=now()+ms*1000L; do{ long l=(end-now())/1000; struct pollfd f={libinput_get_fd(li),POLLIN,0}; poll(&f,1,l>0?l:0); libinput_dispatch(li); struct libinput_event*v;
  while((v=libinput_get_event(li))){ switch(libinput_event_get_type(v)){ case LIBINPUT_EVENT_POINTER_MOTION:{struct libinput_event_pointer*m=libinput_event_get_pointer_event(v);px+=libinput_event_pointer_get_dx(m);py+=libinput_event_pointer_get_dy(m);break;}
    case LIBINPUT_EVENT_POINTER_BUTTON: btn=libinput_event_pointer_get_button_state(libinput_event_get_pointer_event(v)); break;
    case LIBINPUT_EVENT_POINTER_SCROLL_FINGER: scr++; break; default:; } libinput_event_destroy(v);} }while(now()<end); }
static int tid=1,cx[5],cy[5],cur=0;
static void sl(int s){ if(s!=cur){e(EV_ABS,ABS_MT_SLOT,s);cur=s;} }
static void pos(int s,double x,double y){int X=x*U,Y=y*U; if(X!=cx[s])e(EV_ABS,ABS_MT_POSITION_X,cx[s]=X); if(Y!=cy[s])e(EV_ABS,ABS_MT_POSITION_Y,cy[s]=Y);}
static void down(int s,double x,double y,int cnt){sl(s);e(EV_ABS,ABS_MT_TRACKING_ID,tid++);pos(s,x,y);if(cnt==1){e(EV_KEY,BTN_TOUCH,1);e(EV_KEY,BTN_TOOL_FINGER,1);}else{e(EV_KEY,BTN_TOOL_FINGER,0);e(EV_KEY,BTN_TOOL_DOUBLETAP,1);}syn();pump(8);}
static void up(int s,int left){sl(s);e(EV_ABS,ABS_MT_TRACKING_ID,-1);if(!left){e(EV_KEY,BTN_TOUCH,0);e(EV_KEY,BTN_TOOL_FINGER,0);}else{e(EV_KEY,BTN_TOOL_DOUBLETAP,0);e(EV_KEY,BTN_TOOL_FINGER,1);}syn();pump(8);}
static void press(int v){e(EV_KEY,BTN_LEFT,v);syn();pump(8);}
static int live; static void rest(int ms){ if(!live){pump(ms);return;} for(int i=0;i<ms/8;i++){e(EV_MSC,MSC_TIMESTAMP,i*8000);syn();pump(8);} }
static void go(int s,double x0,double y0,double x1,double y1,int ms){int k=ms/8;for(int i=1;i<=k;i++){sl(s);pos(s,x0+(x1-x0)*i/k,y0+(y1-y0)*i/k);if(n)syn();pump(8);}}
static void say(const char*w){static double lx,ly;printf("%-46s moved %6.0f %6.0f  button %d\n",w,px-lx,py-ly,btn);lx=px;ly=py;}
int main(int c,char**v){ live=getenv("LIVE")!=0; int p[2];if(pipe2(p,O_NONBLOCK|O_CLOEXEC))return 1;rd=p[0];wr=p[1]; li=libinput_path_create_context(&I,0); libinput_log_set_handler(li,lg);libinput_log_set_priority(li,LIBINPUT_LOG_PRIORITY_INFO);
  if(c>1){libinput_plugin_system_append_path(li,v[1]);printf("plugins: %d\n",libinput_plugin_system_load_plugins(li,0));}
  struct libinput_device*d=libinput_path_add_device(li,"/dev/input/event4"); if(!d){puts("no device");return 1;}
  libinput_device_config_tap_set_enabled(d,1);libinput_device_config_accel_set_speed(d,.2);pump(300);
  down(0,30,30,1);go(0,30,30,94,30,300);say("no drag, to the right edge");rest(500);say("  resting there 0.5 s");up(0,0);pump(400);
  down(0,30,30,1);press(1);go(0,30,30,94,30,300);say("button held, to the right edge");rest(500);say("  resting there 0.5 s");rest(500);say("  0.5 s more");go(0,94,30,94,40,150);say("  sliding down along the edge");go(0,94,40,70,40,150);say("  back in");rest(300);say("  resting inside");press(0);pump(100);up(0,0);pump(400);say("  let go");
  down(0,70,40,1);rest(100);say("new touch at the same place, no jump");go(0,70,40,60,40,100);say("  10 mm left");up(0,0);pump(400);
  down(0,30,30,1);pump(40);up(0,0);pump(60);down(0,30,30,1);go(0,30,30,30,4,250);say("tap and drag, to the top");rest(500);say("  resting there 0.5 s");up(0,0);pump(600);say("  let go");
  down(0,50,30,1);press(1);go(0,50,30,50,62,250);say("button held, to the bottom");rest(500);say("  resting there 0.5 s");press(0);up(0,0);pump(400);
  down(0,50,30,1);press(1);go(0,50,30,3,3,250);say("button held, to the top left corner");rest(500);say("  resting there 0.5 s");press(0);say("  button up at the edge");rest(300);say("  still there 0.3 s");up(0,0);pump(400);
  down(1,40,62,1);press(1);down(0,50,30,2);go(0,50,30,60,30,150);say("thumb holds at the bottom, finger moves");rest(500);say("  both resting 0.5 s");go(0,60,30,95,30,200);say("  finger to the right edge");rest(500);say("  resting there 0.5 s");press(0);up(0,1);up(1,0);pump(400);say("  let go");
  scr=0;down(0,40,30,1);down(1,55,30,2);for(int i=1;i<30;i++){sl(0);pos(0,40,30-i*.9);sl(1);pos(1,55,30-i*.9);syn();pump(8);}int a=scr;rest(300);printf("two fingers scrolling to the top: %d scroll events, then %d while resting\n",a,scr-a);up(1,1);up(0,0);rest(300);say("  pointer");
  down(0,97,30,1);press(1);pump(400);press(0);up(0,0);rest(300);say("a click right at the edge"); return 0;}
