package app.shashsignal.drive;
import java.io.*;
import java.net.*;
class QualityTest {
 static String master="https://test.invalid/live/master.m3u8";
 static String check(String text,int limit)throws Exception{
  return Quality.choose(new BufferedReader(new StringReader(text)),new URL(master),master,limit);
 }
 public static void main(String[] args)throws Exception{
  String s="#EXTM3U\n";
  for(int h:new int[]{720,1080,360,540})s+="#EXT-X-STREAM-INF:BANDWIDTH=1000,RESOLUTION=1920x"+h+"\n"+h+".m3u8\n";
  assert check(s,0).equals(master);
  assert check(s,Integer.MAX_VALUE).endsWith("/1080.m3u8");
  assert check(s,720).endsWith("/720.m3u8");
  assert check(s,480).endsWith("/360.m3u8");
  assert check(s,240).endsWith("/360.m3u8");
  assert check(s+"#EXT-X-MEDIA:TYPE=AUDIO,URI=\"sound.m3u8\"\n",720).equals(master);
  assert check("#EXTM3U\n#EXTINF:5\nseg.ts",720).equals(master);
  System.out.println("7 selection tests passed");
 }
}
