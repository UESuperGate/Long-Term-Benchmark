import java.io.*;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import org.jsoup.Jsoup;
import org.jsoup.parser.Tag;
import org.apache.commons.text.StringEscapeUtils;
public class TitleOracle {
 public static void main(String[] args) throws Exception {
  BufferedReader reader=new BufferedReader(new InputStreamReader(System.in,StandardCharsets.UTF_8));String line;
  while((line=reader.readLine())!=null) {
   if(line.startsWith("tag:")) {String name=line.substring(4);Tag tag=Tag.valueOf(name);System.out.println(name+"\t"+tag.isBlock()+"\t"+tag.formatAsBlock()+"\t"+tag.preserveWhitespace());}
   else {String input=new String(Base64.getDecoder().decode(line),StandardCharsets.UTF_8);String text=Jsoup.parse(StringEscapeUtils.unescapeHtml4(input)).text();System.out.println(Base64.getEncoder().encodeToString(text.getBytes(StandardCharsets.UTF_8)));}
  }
 }
}
