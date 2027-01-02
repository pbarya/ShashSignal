package app.shashsignal.drive;

import android.app.*;
import android.os.*;
import android.content.*;
import android.media.*;
import android.media.session.*;
import android.view.SurfaceHolder;
import java.io.*;
import java.util.*;
import org.json.*;

public class RadioService extends Service {
 static class Channel {
  final String name,url,hdUrl,lang,group,section,search;
  final boolean quick,tv;
  Channel(JSONObject o)throws JSONException{
   name=o.getString("name");url=o.getString("url");hdUrl=o.optString("macPlaybackURL",url);lang=o.getString("languages");
   group=o.getString("group");section=o.optString("section",group);tv=group.equals("Live TV");
   quick=o.optBoolean("quick");search=(name+" "+group+" "+lang+" "+section+" "+o.optString("region")).toLowerCase(Locale.ROOT);
  }
 }
 final List<Channel> channels=new ArrayList<>(),queue=new ArrayList<>();
 final Handler handler=new Handler(Looper.getMainLooper());
 Channel current;
 SharedPreferences prefs;
 Set<String> stars;
 MediaPlayer player;
 MediaSession session;
 AudioManager audio;
 AudioFocusRequest request;
 SurfaceHolder surface;
 String status="Ready";
 boolean playing,duck,transientPause;
 long sleepAt;
 float volume;
 Runnable callback;
 String quality="Best";
 boolean pinned,autoRetry;
 int height;
 Runnable onSize;
 Runnable timeout=()->retry("Timed out · tap play to retry");
 void retry(String reason){
  if(pinned&&!transientPause){startChannel(current,true);}else stop(reason);
 }
 void quality(String name){
  quality=name;prefs.edit().putString("quality",name).apply();
  if(current.tv&&player!=null)play(current);else changed();
 }
 String resolution(){return height>0?height+"p":"";}
 void source(MediaPlayer p,String url){
  if(p!=player)return;
  pinned=!url.equals(playbackURL(current));
  try{p.setDataSource(url);p.prepareAsync();}
  catch(Exception e){retry("Stream unavailable");}
 }
 Runnable sleep=()->{sleepAt=0;stop("Sleep timer ended");};
 class Link extends Binder { RadioService get(){return RadioService.this;} }
 public IBinder onBind(Intent intent){return new Link();}
 public void onCreate(){
  super.onCreate();
  prefs=getSharedPreferences("library",0);
  quality=prefs.getString("quality",isPhone() ? "Auto" : "Best");
  stars=new HashSet<>(prefs.getStringSet("stars",Collections.emptySet()));
  volume=prefs.getFloat("volume",0.65f);
  try(BufferedReader r=new BufferedReader(new InputStreamReader(getAssets().open("stations.json"),"UTF-8"))){
   JSONArray list=new JSONArray(r.readLine());
   for(int i=0;i<list.length();i++){
    Channel x=new Channel(list.getJSONObject(i));channels.add(x);
    if(x.quick)queue.add(x);
    if(x.url.equals(prefs.getString("last","")))current=x;
   }
  }catch(Exception e){throw new IllegalStateException(e);}
  if(current==null)current=channels.get(0);
  if(!queue.contains(current)){queue.clear();for(Channel c:channels)if(current.section.equals(c.section))queue.add(c);}
  audio=getSystemService(AudioManager.class);
  request=new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN).setAudioAttributes(attrs()).setOnAudioFocusChangeListener(f->{
   if(f==AudioManager.AUDIOFOCUS_LOSS){stop("Paused");}
   else if(f==AudioManager.AUDIOFOCUS_LOSS_TRANSIENT && playing){
    try{player.pause();playing=false;transientPause=true;status="Interrupted";publish();}catch(Exception e){stop("Paused");}
   }else if(f==AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK){duck=true;applyVolume();}
   else if(f==AudioManager.AUDIOFOCUS_GAIN){
    duck=false;applyVolume();
    if(transientPause && player!=null){try{player.start();transientPause=false;playing=true;status="Playing";publish();}catch(Exception e){stop("Paused");}}
   }
  },handler).build();
  session=new MediaSession(this,"ShashSignal");
  session.setCallback(new MediaSession.Callback(){
   public void onPlay(){if(player==null)play(current);}
   public void onPause(){stop("Paused");}
   public void onStop(){stop("Stopped");}
   public void onSkipToNext(){step(1);}
   public void onSkipToPrevious(){step(-1);}
  });
  getSystemService(NotificationManager.class).createNotificationChannel(new NotificationChannel("live","Live playback",NotificationManager.IMPORTANCE_LOW));
 }
 AudioAttributes attrs(){return new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build();}
 void setVolume(float v){volume=v;applyVolume();prefs.edit().putFloat("volume",v).apply();}
 void applyVolume(){float v=volume*(duck?0.2f:1f);if(player!=null)player.setVolume(v,v);}
 void timer(int minutes){
  handler.removeCallbacks(sleep);sleepAt=minutes==0?0:SystemClock.elapsedRealtime()+minutes*60000L;
  if(minutes!=0)handler.postDelayed(sleep,minutes*60000L);changed();
 }
 void toggleStar(Channel c){if(!stars.add(c.url))stars.remove(c.url);prefs.edit().putStringSet("stars",new HashSet<>(stars)).apply();changed();}
 void changed(){if(callback!=null)callback.run();}
 void select(Channel c,List<Channel> items){queue.clear();queue.addAll(items);play(c);}
 void step(int n){if(queue.isEmpty())return;play(queue.get((queue.indexOf(current)+n+queue.size())%queue.size()));}
 void toggle(){if(player!=null)stop("Paused");else play(current);}
 void display(SurfaceHolder h){surface=h;if(player!=null)try{player.setDisplay(h);}catch(Exception ignored){}}
 void play(Channel c){startChannel(c,false);}
 boolean isPhone() { return getPackageName().equals("app.shashsignal.mobile"); }
 String playbackURL(Channel channel) { return isPhone() ? channel.hdUrl : channel.url; }
 void startChannel(Channel c,boolean fallback){
  String address = playbackURL(c);
  pinned=false;autoRetry=fallback;height=0;
  release();current=c;status="Connecting";
  prefs.edit().putString("last",c.url).apply();
  try{
   if(audio.requestAudioFocus(request)!=AudioManager.AUDIOFOCUS_REQUEST_GRANTED){stop("Audio busy");return;}
   startForegroundService(new Intent(this,RadioService.class));
   MediaPlayer p=new MediaPlayer();player=p;session.setActive(true);publish();
   p.setAudioAttributes(attrs());p.setWakeMode(this,PowerManager.PARTIAL_WAKE_LOCK);
   if(c.tv && surface!=null)p.setDisplay(surface);
   applyVolume();
   p.setOnVideoSizeChangedListener((mp,w,h)->{
    if(mp==player){height=h;if(onSize!=null)onSize.run();changed();}
   });
   p.setOnPreparedListener(mp->{
    if(player!=mp)return;
    handler.removeCallbacks(timeout);
    try{mp.start();playing=true;status="Playing";publish();}catch(Exception e){stop("Unable to play");}
   });
   p.setOnInfoListener((mp,what,extra)->{
    if(player==mp && playing){
     if(what==MediaPlayer.MEDIA_INFO_BUFFERING_START){status="Buffering";handler.removeCallbacks(timeout);handler.postDelayed(timeout,pinned?9000:30000);}
     if(what==MediaPlayer.MEDIA_INFO_BUFFERING_END){status="Playing";handler.removeCallbacks(timeout);}
     changed();
    }return false;
   });
   p.setOnErrorListener((mp,w,e)->{if(mp==player)retry("Unavailable · tap play to retry");return true;});
   p.setOnCompletionListener(mp->{if(mp==player)stop("Stream ended");});
   handler.postDelayed(timeout,pinned?9000:30000);
   String preference=quality;
   if(c.tv && !fallback && !"Auto".equals(preference)){
    new Thread(()->{
     String best=Quality.resolve(address,preference);
     handler.post(()->{if(player==p){source(p,best);if(p==player&&pinned){handler.removeCallbacks(timeout);handler.postDelayed(timeout,15000);}}});
    },"TV-quality").start();
   }else source(p,address);
  }catch(Exception e){stop("Unavailable · tap play to retry");}
 }
 void release(){
  handler.removeCallbacks(timeout);playing=false;transientPause=false;duck=false;
  MediaPlayer old=player;player=null;
  if(old!=null){try{old.setDisplay(null);}catch(Exception ignored){}new Thread(old::release).start();}
 }
 void stop(String s){
  release();status=s;audio.abandonAudioFocusRequest(request);
  publish();stopForeground(STOP_FOREGROUND_REMOVE);stopSelf();
 }
 void publish(){
  int state=playing?PlaybackState.STATE_PLAYING:player==null||transientPause?PlaybackState.STATE_PAUSED:PlaybackState.STATE_BUFFERING;
  session.setPlaybackState(new PlaybackState.Builder().setActions(PlaybackState.ACTION_PLAY_PAUSE|PlaybackState.ACTION_PLAY|PlaybackState.ACTION_PAUSE|PlaybackState.ACTION_STOP|PlaybackState.ACTION_SKIP_TO_NEXT|PlaybackState.ACTION_SKIP_TO_PREVIOUS).setState(state,PlaybackState.PLAYBACK_POSITION_UNKNOWN,playing?1:0).build());
  session.setMetadata(new MediaMetadata.Builder().putString(MediaMetadata.METADATA_KEY_TITLE,current.name).putString(MediaMetadata.METADATA_KEY_ARTIST,"ShashSignal · "+current.section).build());
  if(player!=null){
   PendingIntent open=PendingIntent.getActivity(this,0,new Intent(this,Home.class),PendingIntent.FLAG_IMMUTABLE);
   Notification.Builder b=new Notification.Builder(this,"live").setSmallIcon(android.R.drawable.ic_media_play).setContentTitle(current.name).setContentText(status+" · ShashSignal").setOngoing(true).setContentIntent(open).setStyle(new Notification.MediaStyle().setMediaSession(session.getSessionToken()).setShowActionsInCompactView(0,1,2));
   String[] actions={"Previous","Stop","Next"};int[] icons={android.R.drawable.ic_media_previous,android.R.drawable.ic_media_pause,android.R.drawable.ic_media_next};
   for(int i=0;i<3;i++)b.addAction(icons[i],actions[i],PendingIntent.getService(this,i,new Intent(this,RadioService.class).setAction(actions[i]),PendingIntent.FLAG_IMMUTABLE));
   startForeground(1,b.build());
  }
  changed();
 }
 public int onStartCommand(Intent i,int f,int id){
  if(i!=null&&i.getAction()!=null){
   if(i.getAction().equals("Stop"))stop("Paused");else step(i.getAction().equals("Next")?1:-1);
  }
  if(player==null)stopSelf();return START_NOT_STICKY;
 }
 public void onDestroy(){handler.removeCallbacksAndMessages(null);release();audio.abandonAudioFocusRequest(request);session.release();super.onDestroy();}
}
