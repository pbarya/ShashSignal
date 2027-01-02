package app.shashsignal.drive;

import android.app.*;
import android.os.*;
import android.view.*;
import android.view.inputmethod.InputMethodManager;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.widget.*;
import android.text.*;
import android.util.TypedValue;
import java.util.*;
import app.shashsignal.drive.RadioService.Channel;

public class Home extends Activity {
 static final int BG=0xff09191e,PANEL=0xff11292f,CARD=0xff19353c,MINT=0xff7ce5cf,IVORY=0xfff6f4e9,SUB=0xffacc3c5,GOLD=0xffffbd71;
 final String[] tabs={"Quick picks","Favourites","All TV","National news","UP & Uttarakhand","Music TV","Lucknow","Delhi","Kanpur","Hindi","Punjabi","Haryanvi music","Haryana regional","News","Hindi and other languages","All"};
 String tab="Quick picks",q="";
 RadioService r;
 ArrayList<Channel> items=new ArrayList<>();
 FrameLayout root,cinema;
 LinearLayout chips,deck;
 TextView title,subtitle,status,watch,play,heart,timer,heading;
 EditText search;
 ListView list;
 boolean wide,small,bound;
 Channel watching;
 SurfaceView screen;
 TextView quality,badge;
 LinearLayout videoActions;
 boolean full, changingChannel;
 final Handler controlsHandler = new Handler(Looper.getMainLooper());
 LinearLayout channelPanel;
 TextView showChannels, videoToggle;
 final Runnable hideControls = () -> {
  if (full && channelPanel != null) setPanelVisible(false);
 };
 AlertDialog qualityDialog;

 private final Map<String, SortedSet<Integer>> heightsByChannel = new HashMap<>();
 private final Set<String> loadingHeights = new HashSet<>();

 void loadQualityLevels(Channel channel) {
  String address = r.playbackURL(channel);
  if (heightsByChannel.containsKey(address) || !loadingHeights.add(address)) return;
  new Thread(() -> {
   SortedSet<Integer> heights = Quality.advertisedHeights(address);
   runOnUiThread(() -> {
    loadingHeights.remove(address);
    if (!heights.isEmpty()) heightsByChannel.put(address, heights);
   });
  }, "Read-TV-resolutions").start();
 }
 void qualityMenu() {
  if (r == null || !r.current.tv) return;
  controlsHandler.removeCallbacks(hideControls);
  if (qualityDialog != null && qualityDialog.isShowing()) return;
  Channel channel = r.current;
  loadQualityLevels(channel);
  List<String> values = new ArrayList<>();
  List<String> labels = new ArrayList<>();
  values.add("Auto");
  labels.add("Auto");
  for (int height : heightsByChannel.getOrDefault(r.playbackURL(channel), Collections.emptySortedSet())) {
   values.add(height + "p");
   labels.add("Up to " + height + "p");
  }
  String size = r.resolution();
  String title = size.isEmpty() ? "Video quality" : "Video quality · playing at " + size;
  if (labels.size() == 1) title += " · Auto only";
  qualityDialog = new AlertDialog.Builder(this)
   .setTitle(title)
   .setSingleChoiceItems(labels.toArray(new String[0]), values.indexOf(r.quality), (dialog, index) -> {
    if (r.current == channel) r.quality(values.get(index));
    dialog.dismiss();
   })
   .setNegativeButton("Cancel", null).create();
  qualityDialog.setOnDismissListener(dialog -> scheduleHide());
  qualityDialog.show();
 }

 int d(int v){return Math.round(v*getResources().getDisplayMetrics().density);}
 LinearLayout.LayoutParams lp(int w,int h,float f){return new LinearLayout.LayoutParams(w,h,f);}
 LinearLayout box(boolean vertical){
  LinearLayout l=new LinearLayout(this);l.setOrientation(vertical?1:0);l.setGravity(Gravity.CENTER_VERTICAL);return l;
 }
 GradientDrawable bg(int c,int radius){GradientDrawable g=new GradientDrawable();g.setColor(c);g.setCornerRadius(d(radius));return g;}
 TextView text(String s,int size,int color,boolean bold){
  TextView t=new TextView(this);t.setText(s);t.setTextSize(TypedValue.COMPLEX_UNIT_SP,size);t.setTextColor(color);t.setGravity(Gravity.CENTER_VERTICAL);t.setSingleLine(true);t.setEllipsize(TextUtils.TruncateAt.END);
  if(bold)t.setTypeface(Typeface.create("sans-serif-medium",Typeface.NORMAL));return t;
 }
 TextView button(String s,int size,int color,int fill,View.OnClickListener click){
  TextView t=text(s,size,color,true);t.setGravity(Gravity.CENTER);t.setBackground(bg(fill,15));t.setPadding(d(12),0,d(12),0);t.setOnClickListener(click);t.setFocusable(true);
  t.setForeground(new android.graphics.drawable.RippleDrawable(android.content.res.ColorStateList.valueOf(0x33ffffff),null,bg(Color.WHITE,15)));return t;
 }
 void gap(LinearLayout b,int n){b.addView(new Space(this),b.getOrientation()==1?lp(1,d(n),0):lp(d(n),1,0));}
 ServiceConnection connection=new ServiceConnection(){
  public void onServiceConnected(ComponentName c,IBinder b){r=((RadioService.Link)b).get();build();r.callback=Home.this::update;update();}
  public void onServiceDisconnected(ComponentName c){finish();}
 };
 public void onCreate(Bundle b){
  super.onCreate(b);
  getWindow().setStatusBarColor(BG);getWindow().setNavigationBarColor(BG);setVolumeControlStream(android.media.AudioManager.STREAM_MUSIC);
  if(b!=null){tab=b.getString("tab",tab);q=b.getString("q","");}
  root=new FrameLayout(this);root.setBackgroundColor(BG);setContentView(root);
  bound=bindService(new Intent(this,RadioService.class),connection,BIND_AUTO_CREATE);
 }
 public void onSaveInstanceState(Bundle b){b.putString("tab",tab);b.putString("q",q);super.onSaveInstanceState(b);}
 public void onDestroy() {
  controlsHandler.removeCallbacksAndMessages(null);
  hideVideo();
  if (r != null) { r.callback = null; r.onSize = null; }
  if (bound) unbindService(connection);
  super.onDestroy();
 }
 public void onPause() { hideVideo(); super.onPause(); }
 public void onBackPressed() {
  if (cinema != null) hideVideo();
  else if (!q.isEmpty()) search.setText("");
  else super.onBackPressed();
 }
 void build(){
  int w=getResources().getConfiguration().screenWidthDp,h=getResources().getConfiguration().screenHeightDp;
  wide=w>=740 && w>h;small=h<540||w<560;
  root.removeAllViews();LinearLayout outer=box(true);outer.setPadding(d(small?12:24),d(10),d(small?12:24),d(12));root.addView(outer,-1,-1);
  LinearLayout top=box(false);outer.addView(top,-1,d(56));
  ImageView logo=new ImageView(this);logo.setImageResource(getResources().getIdentifier("radio","drawable",getPackageName()));top.addView(logo,d(48),d(48));gap(top,6);
  top.addView(text("ShashSignal",small?19:24,IVORY,true),lp(0,-1,1));
  if(w>=560){
   search=new EditText(this);search.setSingleLine();search.setTextSize(17);search.setBackground(bg(PANEL,15));search.setHint("Search all channels");search.setHintTextColor(SUB);search.setTextColor(IVORY);search.setPadding(d(16),0,d(10),0);top.addView(search,d(Math.min(340,w/3)),d(49));gap(top,10);
  }else {
   search=new EditText(this);search.setSingleLine();search.setHint("Search all channels");search.setTextColor(IVORY);search.setHintTextColor(SUB);outer.addView(search,-1,d(48));
  }
  timer=button("Sleep",16,SUB,PANEL,v->sleepDialog());top.addView(timer,-2,d(49));
  gap(outer,8);
  HorizontalScrollView scroll=new HorizontalScrollView(this);scroll.setHorizontalScrollBarEnabled(false);chips=box(false);scroll.addView(chips,-2,-1);outer.addView(scroll,-1,d(51));
  for(String name:tabs){
   TextView t=button(name,16,SUB,PANEL,v->{tab=name;search.setText("");search.clearFocus();getSystemService(InputMethodManager.class).hideSoftInputFromWindow(search.getWindowToken(),0);update();list.setSelection(0);});
   chips.addView(t,-2,d(49));gap(chips,8);
   if(name.equals(tab))t.post(()->scroll.scrollTo(Math.max(0,t.getLeft()-d(16)),0));
  }
  gap(outer,small?10:18);
  LinearLayout main=box(!wide);outer.addView(main,lp(-1,0,1));
  deck=box(true);deck.setGravity(Gravity.CENTER_VERTICAL);
  GradientDrawable panel=new GradientDrawable(GradientDrawable.Orientation.TL_BR,new int[]{0xff1b5155,0xff103138,0xff112b32});panel.setCornerRadius(d(24));deck.setBackground(panel);
  int pad=d(small?12:20);deck.setPadding(pad,pad,pad,pad);
  main.addView(deck,wide?lp(d(Math.min(500,Math.max(318,(int)(w*0.39)))),-1,0):lp(-1,-2,0));
  LinearLayout line=box(false);deck.addView(line,-1,d(48));
  status=text("Ready",14,MINT,true);line.addView(status,lp(0,-1,1));
  heart=button("♡",28,GOLD,0x16000000,v->r.toggleStar(r.current));heart.setContentDescription("Toggle favourite");line.addView(heart,d(60),d(48));
  if(wide && h>615){deck.addView(new Landscape(this),lp(-1,0,1));}
  gap(deck,6);title=text("",small?23:30,IVORY,true);title.setSingleLine(false);title.setMaxLines(2);title.setAutoSizeTextTypeUniformWithConfiguration(17,small?23:31,1,TypedValue.COMPLEX_UNIT_SP);deck.addView(title,-1,d(small?50:76));
  subtitle=text("",15,SUB,false);deck.addView(subtitle,-1,d(26));gap(deck,small?8:18);
  LinearLayout transport=box(false);transport.setGravity(Gravity.CENTER);deck.addView(transport,-1,d(small?55:68));
  TextView prev=button("❮",23,IVORY,CARD,v->r.step(-1));prev.setContentDescription("Previous channel");transport.addView(prev,lp(0,-1,1));gap(transport,10);
  play=button("Play",20,BG,MINT,v->r.toggle());transport.addView(play,lp(0,-1,2));gap(transport,10);
  TextView next=button("❯",23,IVORY,CARD,v->r.step(1));next.setContentDescription("Next channel");transport.addView(next,lp(0,-1,1));
  videoActions=box(false);
  watch=button("Watch live",16,BG,GOLD,v->showVideo());
  quality=button("Best",16,IVORY,CARD,v->qualityMenu());quality.setContentDescription("Video quality");
  videoActions.addView(watch,lp(0,-1,1));gap(videoActions,8);videoActions.addView(quality,-2,-1);
  LinearLayout.LayoutParams vp=lp(-1,d(50),0);vp.topMargin=d(10);deck.addView(videoActions,vp);
  if(h>550){
   LinearLayout vol=box(false);vol.addView(text("Volume",14,SUB,false),-2,-1);
   SeekBar seek=new SeekBar(this);seek.setProgress(Math.round(100*r.volume));seek.setContentDescription("Player volume");seek.setProgressTintList(android.content.res.ColorStateList.valueOf(MINT));seek.setThumbTintList(android.content.res.ColorStateList.valueOf(MINT));
   seek.setOnSeekBarChangeListener(new SeekBar.OnSeekBarChangeListener(){public void onProgressChanged(SeekBar b,int v,boolean user){if(user)r.setVolume(v/100f);}public void onStartTrackingTouch(SeekBar b){}public void onStopTrackingTouch(SeekBar b){}});
   vol.addView(seek,lp(0,-1,1));deck.addView(vol,-1,d(48));
  }
  gap(main,wide?20:10);LinearLayout right=box(true);main.addView(right,wide?lp(0,-1,1):lp(-1,0,1));
  heading=text("",17,IVORY,true);right.addView(heading,-1,d(36));
  list=new ListView(this);list.setDivider(new android.graphics.drawable.ColorDrawable(BG));list.setDividerHeight(d(7));list.setAdapter(adapter);list.setOnItemClickListener((p,v,i,id)->{Channel c=items.get(i);if(c.tv)selectVideo(c);else if(c==r.current)r.toggle();else r.select(c,items);});
  right.addView(list,lp(-1,0,1));
  search.setText(q);search.addTextChangedListener(new TextWatcher(){
   public void beforeTextChanged(CharSequence s,int a,int b,int c){}
   public void onTextChanged(CharSequence s,int a,int b,int c){q=s.toString();update();list.setSelection(0);}
   public void afterTextChanged(Editable e){}
  });
  outer.setFocusableInTouchMode(true);outer.requestFocus();
 }
 BaseAdapter adapter=new BaseAdapter(){
  public int getCount(){return items.size();}
  public Object getItem(int i){return items.get(i);}
  public long getItemId(int i){return i;}
  public View getView(int i,View reused,ViewGroup parent){
   Channel c=items.get(i);boolean active=c==r.current;
   LinearLayout row=box(false);row.setPadding(d(12),d(6),d(8),d(6));row.setMinimumHeight(d(small?68:80));row.setBackground(bg(active?0xff21494c:PANEL,16));
   TextView type=text(c.tv?"TV":c.group.equals("News")?"AIR":"FM",13,c.tv?GOLD:MINT,true);type.setGravity(Gravity.CENTER);type.setBackground(bg(BG,12));row.addView(type,d(46),d(46));gap(row,12);
   LinearLayout copy=box(true);copy.addView(text(c.name,small?17:19,active?MINT:IVORY,true));copy.addView(text(c.section+"  ·  "+c.lang,14,SUB,false));row.addView(copy,lp(0,-2,1));
   TextView star=button(r.stars.contains(c.url)?"♥":"♡",24,r.stars.contains(c.url)?GOLD:SUB,Color.TRANSPARENT,v->r.toggleStar(c));star.setFocusable(false);star.setContentDescription("Favourite "+c.name);row.addView(star,d(54),d(52));return row;
  }
 };
 void update(){
  if(isFinishing()||r==null)return;
  if (cinema != null && !changingChannel && !r.current.tv) hideVideo();
  Channel c=r.current;title.setText(c.name);subtitle.setText(c.section+"  ·  "+c.lang);status.setText((r.playing?"●  ":"")+r.status);
  heart.setText(r.stars.contains(c.url)?"♥":"♡");play.setText(r.player==null?"Play":r.playing?"Pause":"Stop");
  videoActions.setVisibility(c.tv?View.VISIBLE:View.GONE);
  quality.setText("Quality: "+r.quality);
  watch.setText("Watch live");
  if(c.tv){
   String info=(r.autoRetry?"Auto · ":"")+r.resolution();
   if(!info.isEmpty())status.setText(r.status+"  ·  "+info);
   if(badge!=null)badge.setText(c.name+"  ·  "+(r.height>0?info:r.status));
   if (videoToggle != null) videoToggle.setText(r.player == null ? "Play" : "Pause");
  }
  timer.setText(r.sleepAt==0?"Sleep":"Cancel timer");
  String key=q.trim().toLowerCase(Locale.ROOT);items.clear();
  for(Channel s:r.channels){
   boolean ok=tab.equals("Quick picks")?s.quick:tab.equals("Favourites")?r.stars.contains(s.url):tab.equals("All")||tab.equals("All TV")&&s.tv||tab.equals(s.section);
   if(key.isEmpty()?ok:s.search.contains(key))items.add(s);
  }
  for(int i=0;i<tabs.length;i++){
   TextView t=(TextView)chips.getChildAt(i*2);boolean sel=key.isEmpty()&&tab.equals(tabs[i]);t.setBackground(bg(sel?MINT:PANEL,15));t.setTextColor(sel?BG:SUB);
  }
  heading.setText(items.isEmpty()?(tab.equals("Favourites")&&key.isEmpty()?"Tap a heart to save a channel":"No results"):(key.isEmpty()?tab:"Search results")+"   ·   "+items.size());adapter.notifyDataSetChanged();
 }
 void sleepDialog(){
  String[] choices={"15 minutes","30 minutes","45 minutes","60 minutes","90 minutes","Off"};
  new AlertDialog.Builder(this).setTitle("Sleep timer").setItems(choices,(dialog,i)->r.timer(new int[]{15,30,45,60,90,0}[i])).show();
 }
 List<Channel> tvChannels() {
  ArrayList<Channel> channels = new ArrayList<>();
  for (Channel channel : r.channels) if (channel.tv) channels.add(channel);
  return channels;
 }
 void selectVideo(Channel channel) {
  loadQualityLevels(channel);
  changingChannel = true;
  try {
   if (r.current != channel || r.player == null) r.select(channel, tvChannels());
  } finally { changingChannel = false; }
  if (cinema == null) showVideo();
  else {
   watching = channel;
   refreshChannelTabs();
   setPanelVisible(true);
  }
 }
 void stepVideo(int direction) {
  List<Channel> channels = tvChannels();
  if (channels.isEmpty()) return;
  int next = Math.floorMod(channels.indexOf(r.current) + direction, channels.size());
  selectVideo(channels.get(next));
 }
 void showVideo() {
  if (!r.current.tv || cinema != null) return;
  loadQualityLevels(r.current);
  if (r.player == null) r.play(r.current);
  if (r.player == null) return;
  full = false;
   watching=r.current;cinema=new FrameLayout(this);cinema.setBackgroundColor(Color.BLACK);cinema.setClickable(true);
  screen=new SurfaceView(this);SurfaceView sv=screen;
  cinema.addView(screen,new FrameLayout.LayoutParams(-1,-1,Gravity.CENTER));
  screen.getHolder().addCallback(new SurfaceHolder.Callback(){
   public void surfaceCreated(SurfaceHolder h){if(screen==sv){r.display(h);resize();}}
   public void surfaceChanged(SurfaceHolder h,int format,int w,int hgt){}
   public void surfaceDestroyed(SurfaceHolder h){if(r!=null&&r.surface==h)r.display(null);}
  });
  r.onSize=this::resize;
  channelPanel = box(true);
  channelPanel.setPadding(d(8), d(6), d(8), d(6));
  channelPanel.setBackgroundColor(0xbb09191e);
  TextView gear = button("⚙", 21, IVORY, CARD, v -> qualityMenu());
  gear.setContentDescription("Video quality");
  LinearLayout.LayoutParams gearLayout = lp(d(50), d(44), 0);
  gearLayout.gravity = Gravity.CENTER_HORIZONTAL;
  channelPanel.addView(gear, gearLayout);
  badge = text(watching.name, 17, IVORY, true);
  channelPanel.addView(badge, -1, d(29));

  LinearLayout transport = box(false);
  transport.addView(button("‹", 22, IVORY, CARD, v -> stepVideo(-1)), lp(0, d(44), 1));
  gap(transport, 5);
  videoToggle = button("Pause", 14, IVORY, CARD, v -> { r.toggle(); setPanelVisible(true); });
  transport.addView(videoToggle, lp(0, d(44), 2));
  gap(transport, 5);
  transport.addView(button("Next ›", 14, IVORY, CARD, v -> stepVideo(1)), lp(0, d(44), 2));
  channelPanel.addView(transport);
  gap(channelPanel, 6);
  videoTabs = new HorizontalScrollView(this);
  channelPanel.addView(videoTabs, -1, d(46));
  refreshChannelTabs();
  cinema.addView(channelPanel, new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM));

  TextView expand = button("Full screen", 14, IVORY, CARD, v -> {
   full = !full;
   ((TextView) v).setText(full ? "Window" : "Full screen");
   layoutMovie();
   setPanelVisible(true);
  });
  FrameLayout.LayoutParams topRight = new FrameLayout.LayoutParams(-2, d(44), Gravity.TOP|Gravity.END);
  topRight.setMargins(d(8), d(8), d(8), d(8));
  cinema.addView(expand, topRight);
  TextView close = button("Close video", 14, IVORY, CARD, v -> hideVideo());
  FrameLayout.LayoutParams topLeft = new FrameLayout.LayoutParams(-2, d(44), Gravity.TOP|Gravity.START);
  topLeft.setMargins(d(8), d(8), d(8), d(8));
  cinema.addView(close, topLeft);
  showChannels = button("Show channels", 14, IVORY, CARD, v -> setPanelVisible(true));
  cinema.addView(showChannels, new FrameLayout.LayoutParams(-2, d(44), Gravity.BOTTOM|Gravity.CENTER_HORIZONTAL));
  cinema.setOnClickListener(v -> setPanelVisible(true));
  cinema.setOnGenericMotionListener((v, event) -> {
   if (event.getAction() == MotionEvent.ACTION_SCROLL) { setPanelVisible(true); return true; }
   return false;
  });

  root.addView(cinema);
  layoutMovie();
  setPanelVisible(true);
  cinema.addOnLayoutChangeListener((v,l,t,rr,b,ol,ot,or,ob)->resize());
  getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
  update();
 }
 HorizontalScrollView videoTabs;
 void refreshChannelTabs() {
  videoTabs.removeAllViews();
  LinearLayout strip = box(false);
  videoTabs.addView(strip, -2, -1);
  for (Channel channel : tvChannels()) {
   boolean selected = channel == r.current;
   TextView chip = button(channel.name, 16, selected ? BG : IVORY, selected ? MINT : CARD,
      v -> selectVideo(channel));
   strip.addView(chip, -2, -1);
   gap(strip, 6);
   if (selected) chip.post(() -> { if (videoTabs != null) videoTabs.scrollTo(chip.getLeft(), 0); });
  }
  setPanelVisible(true);
 }
 void setPanelVisible(boolean visible) {
  if (channelPanel == null) return;
  channelPanel.setVisibility(visible ? View.VISIBLE : View.GONE);
  if (showChannels != null) showChannels.setVisibility(visible ? View.GONE : View.VISIBLE);
  scheduleHide();
 }
 void scheduleHide() {
  controlsHandler.removeCallbacks(hideControls);
  if (full && channelPanel != null && channelPanel.getVisibility() == View.VISIBLE
       && (qualityDialog == null || !qualityDialog.isShowing())) {
   controlsHandler.postDelayed(hideControls, 4500);
  }
 }
 void layoutMovie(){
  if(cinema==null)return;
  FrameLayout.LayoutParams pos=new FrameLayout.LayoutParams(-1,-1,Gravity.CENTER);
  if(!full){
   pos.width=Math.max(1,root.getWidth()-d(12));
   pos.height=Math.min(Math.max(1,root.getHeight()-d(12)),pos.width*9/16+d(187));
  }
  cinema.setLayoutParams(pos);
  FrameLayout.LayoutParams layout=(FrameLayout.LayoutParams)screen.getLayoutParams();
  layout.bottomMargin=0;screen.setLayoutParams(layout);
  root.setSystemUiVisibility(full?5894:0);cinema.post(this::resize);
 }
  void resize(){
  if(screen==null||r.player==null||cinema.getWidth()==0)return;
  int w=r.player.getVideoWidth(),h=r.player.getVideoHeight();if(w<1||h<1)return;
  float scale=Math.min((float)cinema.getWidth()/w,(float)(cinema.getHeight()-(0))/h);
  if(scale>0 && (screen.getWidth()!=(int)(w*scale)||screen.getHeight()!=(int)(h*scale))){
   FrameLayout.LayoutParams dim=new FrameLayout.LayoutParams((int)(w*scale),(int)(h*scale),Gravity.CENTER);
   dim.bottomMargin=0;screen.setLayoutParams(dim);
  }
 }
 void hideVideo(){
  if(cinema==null)return;
  controlsHandler.removeCallbacks(hideControls);
  if (qualityDialog != null) { qualityDialog.dismiss(); qualityDialog = null; }
  channelPanel=null;showChannels=null;videoTabs=null;videoToggle=null;badge=null;if(r!=null){r.onSize=null;r.display(null);}
  FrameLayout old=cinema;cinema=null;screen=null;watching=null;root.removeView(old);
  getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);root.setSystemUiVisibility(0);
 }
 static class Landscape extends View{
  Landscape(Context c){super(c);}
  protected void onDraw(Canvas c){
   Paint p=new Paint(Paint.ANTI_ALIAS_FLAG);float w=getWidth(),h=getHeight();if(h<35)return;
   float rad=Math.min(h*.42f,w*.25f);p.setColor(GOLD);c.drawCircle(w*.68f,h*.49f,rad,p);
   for(int k=0;k<3;k++){Path path=new Path();path.moveTo(0,h);for(int i=0;i<=100;i++){float t=i*.01f;path.lineTo(t*w,(float)(h*(.53+.13*k+.10*Math.sin(t*8+k*2)+.04*Math.sin(16*t))));}path.lineTo(w,h);path.close();p.setColor(new int[]{0xff3a8582,0xff226267,0xff103338}[k]);c.drawPath(path,p);}
   p.setColor(MINT);p.setStrokeCap(Paint.Cap.ROUND);p.setStrokeWidth(3);for(int i=0;i<19;i++){float x=w*(.04f+i*.018f),y=h*.35f,v=(float)(h*(.03+.17*Math.abs(Math.sin(i*.83)*Math.sin(i*.17))));c.drawLine(x,y-v,x,y+v,p);}
  }
 }
}
