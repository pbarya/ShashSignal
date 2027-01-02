package app.shashsignal.drive;

import java.io.*;
import java.net.*;
import java.util.*;
import java.util.regex.*;

final class Quality {
 static final String[] names={"Best","Auto","1080p","720p","480p"};
 static final int[] limits={Integer.MAX_VALUE,0,1080,720,480};
 static int index(String name){for(int i=0;i<names.length;i++)if(names[i].equals(name))return i;return 0;}
 static SortedSet<Integer> advertisedHeights(String address) {
  SortedSet<Integer> heights = new TreeSet<>(Collections.reverseOrder());
  HttpURLConnection connection = null;
  try {
   connection = (HttpURLConnection) new URL(address).openConnection();
   connection.setConnectTimeout(4000);
   connection.setReadTimeout(5000);
   try (BufferedReader reader = new BufferedReader(new InputStreamReader(connection.getInputStream(), "UTF-8"))) {
    Pattern pattern = Pattern.compile("RESOLUTION=[0-9]+x([0-9]+)", Pattern.CASE_INSENSITIVE);
    int total = 0;
    for (String line; (line = reader.readLine()) != null && (total += line.length()) < 262144;) {
     if (line.startsWith("#EXTINF")) break;
     if (!line.startsWith("#EXT-X-STREAM-INF:")) continue;
     Matcher match = pattern.matcher(line);
     if (match.find()) heights.add(Integer.parseInt(match.group(1)));
    }
   }
  } catch (IOException | IllegalArgumentException ignored) {
  } finally { if (connection != null) connection.disconnect(); }
  return heights;
 }
 static int limit(String quality) {
  if (quality.matches("[0-9]{1,4}p")) return Integer.parseInt(quality.substring(0, quality.length()-1));
  return limits[index(quality)];
 }
 static String resolve(String master,String quality){
  HttpURLConnection conn=null;
  try{
   conn=(HttpURLConnection)new URL(master).openConnection();
   conn.setConnectTimeout(3500);conn.setReadTimeout(4500);
   conn.setRequestProperty("Accept","application/vnd.apple.mpegurl,application/x-mpegURL,*/*");
   try(BufferedReader reader=new BufferedReader(new InputStreamReader(conn.getInputStream(),"UTF-8"))){
    return choose(reader,conn.getURL(),master,limit(quality));
   }
  }catch(Exception e){return master;}finally{if(conn!=null)conn.disconnect();}
 }
 static String choose(BufferedReader reader,URL base,String master,int limit)throws IOException{
  if(limit==0)return master;
  Pattern height=Pattern.compile("RESOLUTION=[0-9]+x([0-9]+)",Pattern.CASE_INSENSITIVE);
  Pattern rate=Pattern.compile("(?:^|[:,])BANDWIDTH=([0-9]+)");
  String line,variant=null,best=master;int selected=0,bandwidth=0,total=0;
  while((line=reader.readLine())!=null && (total+=line.length())<262144){
   line=line.trim();
   if(line.startsWith("#EXT-X-MEDIA:") && line.contains("TYPE=AUDIO") && line.contains("URI="))return master;
   if(line.startsWith("#EXTINF"))break;
   if(line.startsWith("#EXT-X-STREAM-INF:")){variant=line;continue;}
   if(variant==null||line.isEmpty()||line.startsWith("#"))continue;
   Matcher hm=height.matcher(variant),bm=rate.matcher(variant);variant=null;
   if(!hm.find())continue;
   int h=Integer.parseInt(hm.group(1)),bw=bm.find()?Integer.parseInt(bm.group(1)):0;
   URL url=new URL(base,line);
   if(!url.getProtocol().equals("https")&&!(base.getProtocol().equals("http")&&url.getProtocol().equals("http")))continue;
   if(selected==0 || (h<=limit && (selected>limit||h>selected)) || (selected>limit&&h<selected) || (h==selected&&bw>bandwidth)){
    best=url.toString();selected=h;bandwidth=bw;
   }
  }
  return best;
 }
}
