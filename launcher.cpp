// SPDX-License-Identifier: GPL-3.0-or-later
// PortMaster front end. All paths below are relative to ra2pm.
#include <SDL3/SDL.h>
#define STB_TRUETYPE_IMPLEMENTATION
#include "stb_truetype.h"
#include "game_files.hpp"
#include <algorithm>
#include <array>
#include <fstream>
using std::string;
using std::to_string;
constexpr int W=640,H=480;
const char* games[]={"Red Alert 2","Yuri’s Revenge"};
const char* modes[]={"640x480","800x600","1024x768"};
const char* rates[]={"Низкая","Обычная","Высокая"};
const char* buttons[]={"A / B","B / A"};
struct Options {
 int v[4]={0,0,1,0};
 int count[4]={2,3,3,2};
 void load(){
  std::ifstream f("profile.txt");
  for(int i=0,n;i<4 && f>>n;i++) if(n>=0 && n<count[i]) v[i]=n;
 }
 bool save(){
  std::ofstream f("profile.tmp");
  for(int n:v) f<<n<<" ";
  f<<"\n"; f.close();
  return f.good() && rename("profile.tmp","profile.txt")==0;
 }
 void change(int i,int delta){v[i]=(v[i]+count[i]+delta)%count[i];}
} opt;
struct Report {bool ok; string title, detail;};
Report check(int yr){
 const auto game=yr?ra2build::Game::yr:ra2build::Game::ra2;
 string dir="gamedata";
 for(auto name:{"game.exe","ra2.mix","language.mix","multi.mix","theme.mix","gamemd.exe","ra2md.mix","langmd.mix","multimd.mix","thememd.mix"}){
  if(!yr && !strcmp(name,"gamemd.exe"))break;
  auto file=gamefiles::find_file(dir,name);
  struct stat st{};
  if(stat(file.c_str(),&st)!=0 || !S_ISREG(st.st_mode) || !st.st_size){
   fprintf(stderr,"Missing or empty %s\n",name);
   return {false,"Нужен файл "+string(name),"Скопируйте игру в ra2pm/gamedata"};
  }
 }
 auto exe=gamefiles::find_file(dir,ra2build::exe_name(game));
 struct stat st{}; string digest; long long size=0;
 if(stat(exe.c_str(),&st)!=0 || st.st_size>32*1024*1024 ||
    gamefiles::check_exe(exe,digest,size,game)!=gamefiles::Exe::supported){
   fprintf(stderr,"Unsupported executable %s (%lld bytes) %s\n",exe.c_str(),size,gamefiles::exe_reason().c_str());
   return {false,"Версия "+string(ra2build::exe_name(game))+" не подходит",yr?"Нужна версия 1.001 дополнения":"Нужна версия 1.006 или Steam / EA app"};
 }
 bool movies=gamefiles::is_file(gamefiles::find_file(dir,"binkw32.dll"));
 return {true,"Основные файлы найдены",movies?"Левый стик — курсор, правый — карта":"Без BINKW32.DLL ролики могут не работать"};
}
SDL_Surface* surface;
stbtt_fontinfo font;
using Color=unsigned;
constexpr Color bg=0x101921, paper=0xf8f5eb,gray=0xacc0ca,mint=0x72e5bf,warn=0xffc081;
void rect(int x,int y,int w,int h,Color c){
 SDL_Rect b{x,y,w,h};SDL_FillSurfaceRect(surface,&b,0xff000000|c);
}
int label(int x,int y,string s,int sz,Color c,bool right=false,int limit=590){
 float scale=stbtt_ScaleForPixelHeight(&font,sz);
 const char* p=s.c_str();
 int width=0;
 while(*p){int cp=SDL_StepUTF8(&p,nullptr),adv;stbtt_GetCodepointHMetrics(&font,cp,&adv,nullptr);width+=int(scale*adv+.5f);}
 if(width>limit && sz>12)return label(x,y,s,sz-1,c,right,limit);
 if(right)x-=width;
 while(!s.empty()){
  const char* start=s.c_str();p=start;
  int cp=SDL_StepUTF8(&p,nullptr),adv,w,h,dx,dy;
  s.erase(0,p-start);
  auto a=stbtt_GetCodepointBitmap(&font,scale,scale,cp,&w,&h,&dx,&dy);
  for(int j=0;j<h;j++)for(int i=0;i<w;i++){
   int xx=x+dx+i,yy=y+dy+j;
   if(xx<0||xx>=W||yy<0||yy>=H)continue;
   auto &pix=((Uint32*)((char*)surface->pixels+surface->pitch*yy))[xx];
   unsigned alpha=a[j*w+i],out=0xff000000;
   for(int k:{0,8,16})out|=((((c>>k)&255)*alpha+((pix>>k)&255)*(255-alpha)+127)/255)<<k;
   pix=out;
  }
  stbtt_FreeBitmap(a,nullptr);
  stbtt_GetCodepointHMetrics(&font,cp,&adv,nullptr); x+=int(scale*adv+.5f);
 }
 return x;
}
void draw(int row,Report r){
 rect(0,0,W,H,bg);
 rect(26,23,6,24,mint);rect(37,23,6,24,mint);
 label(56,46,"Red Alert 2",39,paper);
 label(614,42,"PORTMASTER   /   ARM64",21,gray,true);
 rect(26,66,588,1,0x354855);
 const char *names[]={"Игра","Разрешение","Скорость курсора","Клики мыши"};
 const char *values[]={games[opt.v[0]],modes[opt.v[1]],rates[opt.v[2]],buttons[opt.v[3]]};
 for(int i=0;i<4;i++){
  int y=79+48*i;
  if(i==row){rect(26,y,588,44,0x213d43);rect(26,y,4,44,mint);}
  label(42,y+30,names[i],27,i==row?paper:gray);
  label(596,y+30,"‹   "+string(values[i])+"   ›",27,i==row?mint:paper,true,290);
 }
 rect(26,284,588,51,row==4?mint:0x29404b);
 label(42,318,r.ok?"Начать игру":"Проверить файлы",30,row==4?bg:paper);
 label(596,316,r.ok?"START":"A",22,row==4?bg:paper,true);
 rect(27,356,8,8,r.ok?mint:warn);
 label(47,367,r.title,26,r.ok?mint:warn,false,557);label(47,397,r.detail,24,paper,false,558);
 rect(26,421,588,1,0x354855);
 label(26,455,"Крестовина   /   настройка",22,gray);label(614,455,"A   выбор       B   выход",22,gray,true);
}
enum Key{none,up,down,left,right,ok,back,start};
Key eventKey(SDL_Event &e){
 if(e.type==SDL_EVENT_QUIT)return back;
 if(e.type==SDL_EVENT_KEY_DOWN){
  switch(e.key.key){
   case SDLK_UP:return up;case SDLK_DOWN:return down;case SDLK_LEFT:return left;case SDLK_RIGHT:return right;
   case SDLK_RETURN:return ok;case SDLK_ESCAPE:return back;case SDLK_SPACE:return start;
  }
 }
 if(e.type==SDL_EVENT_GAMEPAD_BUTTON_DOWN){
  switch(e.gbutton.button){
   case SDL_GAMEPAD_BUTTON_DPAD_UP:return up;case SDL_GAMEPAD_BUTTON_DPAD_DOWN:return down;
   case SDL_GAMEPAD_BUTTON_DPAD_LEFT:return left;case SDL_GAMEPAD_BUTTON_DPAD_RIGHT:return right;
   case SDL_GAMEPAD_BUTTON_START:return start;case SDL_GAMEPAD_BUTTON_EAST:return ok;case SDL_GAMEPAD_BUTTON_SOUTH:return back;
   case SDL_GAMEPAD_BUTTON_BACK:return back;
  }
 }
 if(e.type==SDL_EVENT_JOYSTICK_HAT_MOTION && !SDL_IsGamepad(e.jhat.which)){
  switch(e.jhat.value){case SDL_HAT_UP:return up;case SDL_HAT_DOWN:return down;case SDL_HAT_LEFT:return left;case SDL_HAT_RIGHT:return right;}
 }
 if(e.type==SDL_EVENT_JOYSTICK_BUTTON_DOWN && !SDL_IsGamepad(e.jbutton.which)){
  switch(e.jbutton.button){case 0:return ok;case 1:return back;case 6:return back;case 7:return start;}
 }
 return none;
}
int main(int argc,char **argv){
 opt.load();
 bool preview=argc==2 && !strcmp(argv[1],"--preview");
 auto status=check(opt.v[0]);
 if(argc==2&&!strcmp(argv[1],"--check")){puts(status.title.c_str());return status.ok?0:3;}
 if(!SDL_Init(SDL_INIT_VIDEO|SDL_INIT_GAMEPAD)){fprintf(stderr,"SDL init: %s\n",SDL_GetError());return 4;}
 size_t bytes=0;auto data=(unsigned char*)SDL_LoadFile("font.ttf",&bytes);
 if(!data || !stbtt_InitFont(&font,data,0)){fprintf(stderr,"font.ttf missing\n");return 4;}
 surface=SDL_CreateSurface(W,H,SDL_PIXELFORMAT_ARGB8888);
 auto window=SDL_CreateWindow("RA2 PortMaster",W,H,preview?0:SDL_WINDOW_FULLSCREEN);
 auto renderer=window?SDL_CreateRenderer(window,nullptr):nullptr;
 if(!surface || !renderer){fprintf(stderr,"SDL video: %s\n",SDL_GetError());return 4;}
 SDL_HideCursor();
 SDL_SetRenderLogicalPresentation(renderer,W,H,SDL_LOGICAL_PRESENTATION_LETTERBOX);
 fprintf(stderr,"SDL %s / %s\n",SDL_GetCurrentVideoDriver(),SDL_GetRendererName(renderer));
 int row=4,code=2;
 bool dirty=true;
 while(true){
  if(dirty){
   draw(row,status);
   auto tex=SDL_CreateTextureFromSurface(renderer,surface);
   if(!tex){fprintf(stderr,"SDL texture: %s\n",SDL_GetError());return 4;}
   SDL_RenderClear(renderer);SDL_RenderTexture(renderer,tex,nullptr,nullptr);SDL_RenderPresent(renderer);
   SDL_DestroyTexture(tex);dirty=false;
   if(preview){code=SDL_SaveBMP(surface,"preview.bmp")?0:5;break;}
  }
  SDL_Event e;
  if(!SDL_WaitEventTimeout(&e,300))continue;
  if(e.type==SDL_EVENT_JOYSTICK_ADDED){
   if(SDL_IsGamepad(e.jdevice.which))SDL_OpenGamepad(e.jdevice.which);
   else SDL_OpenJoystick(e.jdevice.which);
  }
  if(e.type==SDL_EVENT_WINDOW_EXPOSED)dirty=true;
  Key key=eventKey(e);
  if(key==none)continue;
  dirty=true;
  if(key==back)break;
  if(key==up||key==down)row=(row+(key==up?4:1))%5;
  else if(key==start||(key==ok&&row==4)){
   status=check(opt.v[0]);
   if(!opt.save())status={false,"Не удалось записать настройки","Проверьте свободное место на карте памяти"};
   if(status.ok){code=0;break;}
  } else if(row<4){
   opt.change(row,key==left?-1:1);
   if(row==0)status=check(opt.v[0]);
  }
 }
 SDL_free(data);SDL_DestroySurface(surface);SDL_DestroyRenderer(renderer);SDL_DestroyWindow(window);SDL_Quit();
 return code;
}
